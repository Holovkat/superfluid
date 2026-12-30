#!/usr/bin/env python3
"""Hermetic unit tests for bundled JEV gateway & native Superfluid decisions provider.

All tests run strictly against temporary directories and ephemeral loopback mock
servers — real ~/Library/Application Support/JEV Menu Bar/ is NEVER touched.
"""
from __future__ import annotations

import io
import json
import math
import os
import sys
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import Request, urlopen

JEV_DIR = Path(__file__).resolve().parents[1] / "Resources" / "jev"
if str(JEV_DIR) not in sys.path:
    sys.path.insert(0, str(JEV_DIR))

import jev_analytics
import jev_gateway
import superfluid_decisions_provider as sfp


class _MockHTTPResponse:
    def __init__(self, payload: dict, status: int = 200):
        self._raw = json.dumps(payload).encode("utf-8")
        self._stream = io.BytesIO(self._raw)
        self.status = status
        self.headers = {"Content-Type": "application/json"}

    def read(self, *args):
        return self._stream.read(*args)

    def close(self):
        self._stream.close()

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        self.close()
        return False


class SuperfluidDecisionsProviderUnitTests(unittest.TestCase):
    def test_choice_score_noul_normalization_and_calibrated_softmax(self):
        captured_requests: list[dict] = []

        def fake_transport(req: Request, timeout: float = 180):
            body = json.loads(req.data.decode("utf-8"))
            captured_requests.append(body)
            enum_codes = body["response_format"]["json_schema"]["schema"]["properties"]["answer"]["enum"]

            if enum_codes == ["A", "B", "C"]:
                # Choice question: logprobs ln(0.70), ln(0.20), ln(0.10)
                chosen = "A"
                lps = [("A", math.log(0.70)), ("B", math.log(0.20)), ("C", math.log(0.10))]
                prompt_toks, comp_toks = 120, 5
            elif enum_codes == ["0", "1", "2", "3"]:
                # Score question: 4 levels (0..3), probabilities [0.05, 0.15, 0.60, 0.20]
                chosen = "2"
                lps = [
                    ("2", math.log(0.60)),
                    ("3", math.log(0.20)),
                    ("1", math.log(0.15)),
                    ("0", math.log(0.05)),
                ]
                prompt_toks, comp_toks = 130, 5
            elif enum_codes == ["T", "F"]:
                # Noul question: P(true)=0.85, P(false)=0.15
                chosen = "T"
                lps = [("T", math.log(0.85)), ("F", math.log(0.15))]
                prompt_toks, comp_toks = 125, 4
            else:
                raise AssertionError(f"Unexpected enum codes: {enum_codes}")

            content = json.dumps({"answer": chosen}, separators=(",", ":"))
            prefix, suffix = '{"answer":"', '"}'
            return _MockHTTPResponse({
                "id": "chatcmpl-test",
                "object": "chat.completion",
                "model": body["model"],
                "choices": [{
                    "index": 0,
                    "finish_reason": "stop",
                    "message": {"role": "assistant", "content": content},
                    "logprobs": {
                        "content": [
                            {"token": prefix, "logprob": -0.0001, "top_logprobs": [{"token": prefix, "logprob": -0.0001}]},
                            {
                                "token": chosen,
                                "logprob": dict(lps)[chosen],
                                "top_logprobs": [{"token": code, "logprob": lp} for code, lp in lps],
                            },
                            {"token": suffix, "logprob": -0.0001, "top_logprobs": [{"token": suffix, "logprob": -0.0001}]},
                        ]
                    },
                }],
                "usage": {"prompt_tokens": prompt_toks, "completion_tokens": comp_toks, "total_tokens": prompt_toks + comp_toks},
            })

        state = "Ticket #42: Handler returns HTTP 410 and verifies expired message, without checking session table."
        questions = {
            "color": {
                "type": "choice",
                "criteria": {
                    "red": "Select red",
                    "blue": "Select blue",
                    "green": "Select green",
                },
                "instructions": "Pick the dominant status color.",
            },
            "coverage": {
                "type": "score",
                "criteria": [
                    "0 - none",
                    "1 - smoke only",
                    "2 - response checked",
                    "3 - full verification",
                ],
                "instructions": "Rate test coverage.",
            },
            "verified": {
                "type": "noul",
                "criteria": {
                    "true": "Requirement is verified.",
                    "false": "Requirement is not verified.",
                },
                "instructions": "Is the expired response verified?",
            },
        }
        result = sfp.call(
            {"model": "qwen3-8b", "superfluid_url": "http://127.0.0.1:8453"},
            state,
            questions,
            transport=fake_transport,
            timeout=10,
        )

        self.assertEqual(len(captured_requests), 3)
        # Verify strict json_schema, logprobs: true, top_logprobs: 20, temperature: 0, and shared KV prefix
        shared_evidence_prefix = f"EVIDENCE:\n{state}\n\n"
        system_messages = {req["messages"][0]["content"] for req in captured_requests}
        self.assertEqual(len(system_messages), 1)
        for req in captured_requests:
            self.assertEqual(req["temperature"], 0)
            self.assertIs(req["logprobs"], True)
            self.assertEqual(req["top_logprobs"], 20)
            self.assertIs(req["response_format"]["json_schema"]["strict"], True)
            self.assertTrue(req["messages"][1]["content"].startswith(shared_evidence_prefix))

        # Verify Choice normalization + softmax
        choice_ans = result["answers"]["color"]
        self.assertEqual(choice_ans["type"], "choice")
        self.assertEqual(choice_ans["choice"], "red")
        self.assertAlmostEqual(choice_ans["probabilities"]["red"], 0.70, places=6)
        self.assertAlmostEqual(choice_ans["probabilities"]["blue"], 0.20, places=6)
        self.assertAlmostEqual(choice_ans["probabilities"]["green"], 0.10, places=6)
        self.assertAlmostEqual(choice_ans["confidence"], 0.70, places=6)

        # Verify Score normalization + expected value (0*0.05 + 1*0.15 + 2*0.60 + 3*0.20 = 1.95)
        score_ans = result["answers"]["coverage"]
        self.assertEqual(score_ans["type"], "score")
        self.assertAlmostEqual(score_ans["score"], 1.95, places=6)
        self.assertAlmostEqual(score_ans["probabilities"]["2"], 0.60, places=6)
        self.assertAlmostEqual(score_ans["confidence"], 0.60, places=6)

        # Verify Noul normalization
        noul_ans = result["answers"]["verified"]
        self.assertEqual(noul_ans["type"], "noul")
        self.assertAlmostEqual(noul_ans["noul"], 0.85, places=6)
        self.assertIs(noul_ans["value"], True)
        self.assertAlmostEqual(noul_ans["confidence"], 0.85, places=6)

        # Verify aggregated token usage
        self.assertEqual(result["usage"], {"input_tokens": 375, "output_tokens": 14})

    def test_deterministic_fallback_when_runtime_omits_logprobs(self):
        def no_logprobs_transport(req: Request, timeout: float = 180):
            body = json.loads(req.data.decode("utf-8"))
            return _MockHTTPResponse({
                "id": "chatcmpl-nolp",
                "object": "chat.completion",
                "model": body["model"],
                "choices": [{
                    "index": 0,
                    "finish_reason": "stop",
                    "message": {"role": "assistant", "content": '{"answer":"B"}'},
                    "logprobs": None,
                }],
                "usage": {"prompt_tokens": 40, "completion_tokens": 4},
            })

        result = sfp.call(
            {"model": "gemma4-4b", "endpoint": "http://127.0.0.1:8453/v1/chat/completions"},
            "Choose blue.",
            {"pick": {"type": "enum", "choices": ["red", "blue"]}},
            transport=no_logprobs_transport,
        )
        ans = result["answers"]["pick"]
        self.assertEqual(ans["choice"], "blue")
        self.assertEqual(ans["probabilities"], {"red": 0.0, "blue": 1.0})
        self.assertEqual(ans["confidence"], 1.0)


class _MockSuperfluidState:
    def __init__(self):
        self.models = [{"id": "qwen3-4b", "loaded": True, "digest": "sf-rev-1"}]
        self.fail_status: int | None = None
        self.completions_calls = 0
        self.models_calls = 0


class _MockRemoteState:
    def __init__(self):
        self.calls = 0


def _start_mock_superfluid(state: _MockSuperfluidState) -> ThreadingHTTPServer:
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, _fmt, *_args):
            return

        def _send(self, status: int, body: dict):
            raw = json.dumps(body).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self):
            if self.path == "/v1/models":
                state.models_calls += 1
                if state.fail_status:
                    self._send(state.fail_status, {"error": {"message": "Superfluid unavailable"}})
                    return
                self._send(200, {
                    "object": "list",
                    "data": [
                        {
                            "id": m["id"],
                            "object": "model",
                            "created": 1735500000,
                            "owned_by": "superfluid",
                            "loaded": m.get("loaded", True),
                            **({"digest": m["digest"]} if "digest" in m else {}),
                            "architecture": {"input_modalities": ["text"]},
                            "capabilities": {"dialect": {"enable_thinking": True}},
                        }
                        for m in state.models
                    ],
                })
                return
            self._send(404, {"error": "not found"})

        def do_POST(self):
            if self.path == "/v1/chat/completions":
                state.completions_calls += 1
                length = int(self.headers.get("Content-Length", "0"))
                body = json.loads(self.rfile.read(length))
                if state.fail_status:
                    self._send(state.fail_status, {"error": {"message": "Model unavailable"}})
                    return
                codes = body["response_format"]["json_schema"]["schema"]["properties"]["answer"]["enum"]
                chosen = codes[0]
                if len(codes) >= 2:
                    lps = [(codes[0], math.log(0.80)), (codes[1], math.log(0.20))]
                else:
                    lps = [(codes[0], 0.0)]
                content = json.dumps({"answer": chosen}, separators=(",", ":"))
                self._send(200, {
                    "id": "chatcmpl-mock",
                    "object": "chat.completion",
                    "model": body["model"],
                    "choices": [{
                        "index": 0,
                        "finish_reason": "stop",
                        "message": {"role": "assistant", "content": content},
                        "logprobs": {
                            "content": [
                                {"token": '{"answer":"', "logprob": -0.0001, "top_logprobs": []},
                                {
                                    "token": chosen,
                                    "logprob": lps[0][1],
                                    "top_logprobs": [{"token": c, "logprob": lp} for c, lp in lps],
                                },
                                {"token": '"}', "logprob": -0.0001, "top_logprobs": []},
                            ]
                        },
                    }],
                    "usage": {"prompt_tokens": 1000, "completion_tokens": 5, "total_tokens": 1005},
                })
                return
            self._send(404, {"error": "not found"})

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


def _start_mock_remote(state: _MockRemoteState) -> ThreadingHTTPServer:
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, _fmt, *_args):
            return

        def do_POST(self):
            state.calls += 1
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length))
            answers = {}
            for qid, q in body.get("questions", {}).items():
                kind = q["type"]
                if kind == "choice":
                    options = list(q["criteria"].keys())
                    probs = {opt: (0.9 if idx == 0 else 0.1 / max(1, len(options) - 1)) for idx, opt in enumerate(options)}
                    answers[qid] = {"type": "choice", "choice": options[0], "probabilities": probs, "confidence": 0.9}
                elif kind == "score":
                    n = len(q["criteria"])
                    probs = {str(i): (1.0 if i == n - 1 else 0.0) for i in range(n)}
                    answers[qid] = {"type": "score", "score": float(n - 1), "probabilities": probs, "confidence": 0.95}
                else:
                    answers[qid] = {"type": "noul", "noul": 0.92}
            raw = json.dumps({
                "model": body.get("model", "jev-latest"),
                "answers": answers,
                "usage": {"input_tokens": 500, "output_tokens": 10},
            }).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


class BundledGatewayIntegrationTests(unittest.TestCase):
    def setUp(self):
        self.tmpdir = tempfile.TemporaryDirectory(prefix="jev_gateway_test_")
        self.base_dir = Path(self.tmpdir.name)
        real_app_support = (Path.home() / "Library/Application Support/JEV Menu Bar").resolve()
        self.assertNotEqual(self.base_dir.resolve(), real_app_support)

        (self.base_dir / ".secure").mkdir(parents=True, exist_ok=True)
        (self.base_dir / "analytics").mkdir(parents=True, exist_ok=True)

        self.sf_state = _MockSuperfluidState()
        self.sf_server = _start_mock_superfluid(self.sf_state)
        self.sf_url = f"http://127.0.0.1:{self.sf_server.server_port}"

        self.remote_state = _MockRemoteState()
        self.remote_server = _start_mock_remote(self.remote_state)
        self.remote_url = f"http://127.0.0.1:{self.remote_server.server_port}/v1/systemone"

        self.settings_path = self.base_dir / "settings.json"
        self.rates_path = self.base_dir / "rates.json"
        self.typesafe_path = self.base_dir / ".secure" / "typesafe.json"
        self.db_path = self.base_dir / "analytics" / "requests.sqlite3"

        self._write_json(self.typesafe_path, {
            "configs": [{
                "id": "ts-fallback",
                "name": "TypeSafe Cloud",
                "endpoint": self.remote_url,
                "api_key": "test-secret-key",
                "model": "jev-1.16.0",
                "enabled": True,
                "custom_extra_field": "preserve_me",
            }]
        })
        self._write_json(self.rates_path, {
            "rates": {
                "qwen3-4b": {"input_per_mtok": 0.50, "output_per_mtok": 1.00},
                "jev-1.16.0": {"input_per_mtok": 0.042, "output_per_mtok": 0.0},
            }
        })
        self._write_json(self.settings_path, {
            "selected_backend": "superfluid:qwen3-4b",
            "superfluid_decision_model": "qwen3-4b",
            "fallback_to_remote_api": False,
            "fallback_remote_profile_id": "ts-fallback",
            "decision_cache_enabled": True,
            "decision_cache_ttl_days": 14,
            "unrelated_legacy_setting": "keep-intact",
        })

        self.gateway_mod = jev_gateway.load_gateway()
        self.gateway_mod.DATA_DIR = self.base_dir
        self.gateway_mod.SETTINGS_PATH = self.settings_path
        self.gateway_mod.SECURE_DIR = self.base_dir / ".secure"
        self.gateway_mod.RATES_PATH = self.rates_path
        self.gateway_mod.SUPERFLUID_URL = self.sf_url

        # Double-check isolation against real user data directory
        self.assertTrue(str(self.gateway_mod.SETTINGS_PATH.resolve()).startswith(str(self.base_dir.resolve())))

        self.store = jev_analytics.AnalyticsStore(self.db_path, enabled=True, log=lambda _msg: None)
        handler_cls = jev_gateway.make_handler(self.gateway_mod, self.store)
        self.gateway_server = self.gateway_mod.GatewayServer(("127.0.0.1", 0), handler_cls)
        self.gateway_port = self.gateway_server.server_port
        self.gateway_url = f"http://127.0.0.1:{self.gateway_port}"
        threading.Thread(target=self.gateway_server.serve_forever, kwargs={"poll_interval": 0.05}, daemon=True).start()

    def tearDown(self):
        self.gateway_server.shutdown()
        self.gateway_server.server_close()
        self.store.close()
        self.sf_server.shutdown()
        self.sf_server.server_close()
        self.remote_server.shutdown()
        self.remote_server.server_close()
        self.tmpdir.cleanup()

    @staticmethod
    def _write_json(path: Path, data: dict) -> None:
        path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

    def _request(self, method: str, path: str, body: dict | None = None, headers: dict | None = None) -> tuple[int, dict, dict]:
        req_headers = dict(headers or {})
        raw = None
        if body is not None:
            raw = json.dumps(body).encode("utf-8")
            req_headers.setdefault("Content-Type", "application/json")
        req = Request(f"{self.gateway_url}{path}", data=raw, headers=req_headers, method=method)
        try:
            with urlopen(req, timeout=10) as resp:
                return resp.status, dict(resp.headers.items()), json.loads(resp.read().decode("utf-8"))
        except HTTPError as err:
            try:
                payload = json.loads(err.read().decode("utf-8"))
            finally:
                err.close()
            return err.code, dict(err.headers.items()), payload

    @staticmethod
    def _sample_decision_payload() -> dict:
        return {
            "schema": {
                "signal": {
                    "type": "choice",
                    "choices": ["red", "blue"],
                    "instructions": "Pick the signal color mentioned in context.",
                }
            },
            "contexts": ["The indicator light is solid red."],
        }

    def test_health_and_providers_include_superfluid_awareness(self):
        status, _, health = self._request("GET", "/health")
        self.assertEqual(status, 200)
        self.assertEqual(health["selected_backend"], "superfluid:qwen3-4b")
        self.assertEqual(health["backend_status"], "running")
        self.assertEqual(health["model"], "qwen3-4b")
        self.assertEqual(health["model_id"], "sf-rev-1")

        status, _, providers = self._request("GET", "/providers")
        self.assertEqual(status, 200)
        self.assertEqual(providers["superfluid"]["status"], "running")
        provider_ids = {item["id"] for item in providers["providers"]}
        self.assertIn("ts-fallback", provider_ids)
        self.assertIn("superfluid:qwen3-4b", provider_ids)

    def test_replay_cache_hit_miss_bypass_and_model_scope_invalidation(self):
        payload = self._sample_decision_payload()

        # 1. First request -> cache miss, live Superfluid inference
        status, headers, first = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "miss")
        self.assertNotIn("cached", first)
        self.assertEqual(first["results"][0]["decision"]["signal"], "red")
        self.assertAlmostEqual(first["results"][0]["fields"]["signal"]["probability"], 0.80, places=5)
        self.assertEqual(self.sf_state.completions_calls, 1)

        # 2. Second identical request -> replay cache hit, zero Superfluid completions calls
        status, headers, second = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "hit")
        self.assertIs(second.get("cached"), True)
        self.assertEqual(second["results"][0]["decision"]["signal"], "red")
        self.assertEqual(self.sf_state.completions_calls, 1)

        # 3. Third request with X-JEV-No-Cache: 1 -> bypasses cache and runs live
        status, headers, third = self._request("POST", "/v1/decision", payload, headers={"X-JEV-No-Cache": "1"})
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "bypass")
        self.assertNotIn("cached", third)
        self.assertEqual(self.sf_state.completions_calls, 2)

        # 4. Model ID / digest rotation in Superfluid /v1/models invalidates superfluid:<model>@<id> cache key
        self.sf_state.models = [{"id": "qwen3-4b", "loaded": True, "digest": "sf-rev-2"}]
        status, headers, fourth = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "miss")
        self.assertEqual(self.sf_state.completions_calls, 3)

    def test_cache_stats_config_and_clear_endpoints(self):
        payload = self._sample_decision_payload()

        # Perform 1 miss + 1 hit (1000 input tokens, 5 output tokens @ $0.50/1M in, $1.00/1M out)
        self._request("POST", "/v1/decision", payload)
        self._request("POST", "/v1/decision", payload)

        status, _, stats = self._request("GET", "/api/cache/stats")
        self.assertEqual(status, 200)
        expected_keys = {
            "enabled", "ttl_days", "entry_count", "max_rows", "total_requests",
            "cache_hits", "hit_rate", "avoided_input_tokens", "avoided_output_tokens",
            "avoided_cost_usd", "avoided_latency_ms",
        }
        self.assertEqual(set(stats.keys()), expected_keys)
        self.assertIs(stats["enabled"], True)
        self.assertEqual(stats["ttl_days"], 14)
        self.assertEqual(stats["entry_count"], 1)
        self.assertEqual(stats["total_requests"], 2)
        self.assertEqual(stats["cache_hits"], 1)
        self.assertAlmostEqual(stats["hit_rate"], 0.5, places=4)
        self.assertEqual(stats["avoided_input_tokens"], 1000)
        self.assertEqual(stats["avoided_output_tokens"], 5)
        # Avoided cost: (1000 * 0.50 + 5 * 1.00) / 1_000_000 = 0.000505 USD
        self.assertAlmostEqual(stats["avoided_cost_usd"], 0.000505, places=6)
        self.assertGreater(stats["avoided_latency_ms"], 0.0)

        # Update cache config via POST /api/cache/config and confirm settings.json preserves all unrelated keys
        status, _, updated_cfg = self._request("POST", "/api/cache/config", {"enabled": False, "ttl_days": 7})
        self.assertEqual(status, 200)
        self.assertIs(updated_cfg["enabled"], False)
        self.assertEqual(updated_cfg["ttl_days"], 7)

        saved_settings = json.loads(self.settings_path.read_text(encoding="utf-8"))
        self.assertIs(saved_settings["decision_cache_enabled"], False)
        self.assertEqual(saved_settings["decision_cache_ttl_days"], 7)
        self.assertEqual(saved_settings["unrelated_legacy_setting"], "keep-intact")
        self.assertEqual(saved_settings["selected_backend"], "superfluid:qwen3-4b")

        # While disabled, identical request does not hit cache
        calls_before = self.sf_state.completions_calls
        status, headers, _ = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "miss")
        self.assertEqual(self.sf_state.completions_calls, calls_before + 1)

        # Re-enable cache and clear all cached rows
        self._request("POST", "/api/cache/config", {"enabled": True})
        status, _, cleared = self._request("POST", "/api/cache/clear", {})
        self.assertEqual(status, 200)
        self.assertEqual(cleared, {"cleared": 1, "entry_count": 0})

        status, _, stats_after = self._request("GET", "/api/cache/stats")
        self.assertEqual(status, 200)
        self.assertEqual(stats_after["entry_count"], 0)

    def test_fallback_to_remote_api_when_superfluid_unreachable_or_503(self):
        payload = self._sample_decision_payload()

        # Shut down Superfluid completely to simulate unreachable daemon
        self.sf_server.shutdown()
        self.sf_server.server_close()

        # With fallback_to_remote_api=False -> returns HTTP 503 and never calls remote API
        status, headers, err_body = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 503)
        self.assertNotIn("X-JEV-Fallback", headers)
        self.assertEqual(self.remote_state.calls, 0)
        self.assertIn("error", err_body)

        # Enable fallback_to_remote_api -> transparently executes via remote:ts-fallback
        self.gateway_mod.update_settings({
            "fallback_to_remote_api": True,
            "fallback_remote_profile_id": "ts-fallback",
        })
        status, headers, ok_body = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Fallback"), "remote:ts-fallback")
        self.assertEqual(self.remote_state.calls, 1)
        self.assertEqual(ok_body["results"][0]["decision"]["signal"], "red")

    def test_fallback_on_http_503_from_superfluid_completions(self):
        payload = self._sample_decision_payload()
        self.sf_state.fail_status = 503
        self.gateway_mod.update_settings({
            "fallback_to_remote_api": True,
            "fallback_remote_profile_id": "ts-fallback",
        })
        status, headers, ok_body = self._request("POST", "/v1/decision", payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Fallback"), "remote:ts-fallback")
        self.assertEqual(self.remote_state.calls, 1)
        self.assertEqual(ok_body["results"][0]["decision"]["signal"], "red")

    def test_swift_probe_packet_and_analytics_summary_contract(self):
        probe_payload = {
            "context": "The apple on the table is bright red. Answer strictly from the context.",
            "questions": [
                {
                    "id": "probe_color",
                    "type": "choice",
                    "prompt": "What color is the apple?",
                    "options": ["red", "blue"],
                }
            ],
        }
        status, headers, first = self._request("POST", "/v1/decision", probe_payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "miss")
        self.assertEqual(headers.get("X-JEV-Backend"), "superfluid:qwen3-4b")
        self.assertEqual(first["answers"]["probe_color"]["value"], "red")

        status, headers, second = self._request("POST", "/v1/decision", probe_payload)
        self.assertEqual(status, 200)
        self.assertEqual(headers.get("X-JEV-Cache"), "hit")
        self.assertIs(second["cached"], True)
        self.assertEqual(second["answers"]["probe_color"]["value"], "red")

        status, _, analytics = self._request("GET", "/api/analytics")
        self.assertEqual(status, 200)
        self.assertEqual(analytics["summary"]["total_requests"], 2)
        self.assertEqual(analytics["summary"]["cache_hits"], 1)
        self.assertEqual(analytics["summary"]["live_complete"], 1)
        self.assertEqual(len(analytics["recent_outcomes"]), 2)

        # Verify tight-loop read-after-write consistency across repeated cache hits
        for expected_hits in range(2, 7):
            st_post, hdrs_post, _ = self._request("POST", "/v1/decision", probe_payload)
            self.assertEqual(st_post, 200)
            self.assertEqual(hdrs_post.get("X-JEV-Cache"), "hit")
            st_an, _, an_now = self._request("GET", "/api/analytics")
            self.assertEqual(st_an, 200)
            self.assertEqual(an_now["summary"]["cache_hits"], expected_hits)
            self.assertEqual(an_now["summary"]["total_requests"], expected_hits + 1)

    def test_openai_decisions_profile_normalization(self):
        for proto in ("openai", "openai_decisions"):
            for raw_url in (
                "https://api.openai.com",
                "https://api.openai.com/",
                "https://api.openai.com/v1",
                "https://api.openai.com/v1/",
                "https://api.openai.com/v1/decisions",
            ):
                parsed = self.gateway_mod.profile(
                    {
                        "id": f"oai-{proto}",
                        "name": "OpenAI Decisions",
                        "endpoint": raw_url,
                        "api_key": "sk-proj-test",
                        "protocol": proto,
                    },
                    "fallback-id",
                )
                self.assertIsNotNone(parsed, f"Failed for protocol={proto}, url={raw_url}")
                self.assertEqual(parsed["protocol"], "openai_decisions")
                self.assertEqual(parsed["endpoint"], "https://api.openai.com/v1/decisions")
                self.assertEqual(parsed["model"], "gpt-6-luna")

        # Non-official OpenAI Decisions host must still be rejected
        rejected = self.gateway_mod.profile(
            {
                "id": "bad-oai",
                "endpoint": "https://example.com/v1",
                "api_key": "sk-proj-test",
                "protocol": "openai",
            },
            "fallback-id",
        )
        self.assertIsNone(rejected)

    def test_subprocess_entrypoint_with_jev_data_dir_env(self):
        import socket
        import subprocess
        import time

        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
            sock.bind(("127.0.0.1", 0))
            ephemeral_port = sock.getsockname()[1]

        sub_dir = self.base_dir / "subproc_data"
        (sub_dir / ".secure").mkdir(parents=True, exist_ok=True)
        self._write_json(sub_dir / "settings.json", {
            "selected_backend": "superfluid:qwen3-4b",
            "decision_cache_enabled": True,
            "decision_cache_ttl_days": 21,
        })

        env = dict(os.environ)
        env.update({
            "PYTHONDONTWRITEBYTECODE": "1",
            "JEV_DATA_DIR": str(sub_dir),
            "JEV_GATEWAY_HOST": "127.0.0.1",
            "JEV_GATEWAY_PORT": str(ephemeral_port),
            "SUPERFLUID_URL": self.sf_url,
        })
        proc = subprocess.Popen(
            [sys.executable, "-B", str(JEV_DIR / "jev_gateway.py")],
            env=env,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        try:
            health = None
            for _ in range(40):
                try:
                    with urlopen(f"http://127.0.0.1:{ephemeral_port}/health", timeout=1.0) as resp:
                        health = json.loads(resp.read().decode("utf-8"))
                    break
                except Exception:
                    time.sleep(0.05)
            self.assertIsNotNone(health)
            self.assertEqual(health["selected_backend"], "superfluid:qwen3-4b")
            self.assertEqual(health["backend_status"], "running")
            self.assertEqual(health["decision_cache"], {"enabled": True, "ttl_days": 21})
        finally:
            proc.terminate()
            proc.wait(timeout=5)


if __name__ == "__main__":
    unittest.main()
