#!/usr/bin/env python3
"""Observed JEV service entry point. Existing decision adapters remain unchanged."""
from __future__ import annotations

import contextvars
import hmac
import importlib.util
import io
import ipaddress
import json
import os
import sys
import time
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit

_THIS_DIR = str(Path(__file__).resolve().parent)
if _THIS_DIR not in sys.path:
    sys.path.insert(0, _THIS_DIR)

from jev_analytics import PAYLOAD_BODY_LIMIT, AnalyticsStore, Observation, decision_cache_key, label

CURRENT = contextvars.ContextVar("jev_request_observation", default=None)
CSP = ("default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; "
       "connect-src 'self'; img-src 'self' data:; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'")
NAV_SCRIPT = b'<script src="/analytics/portal.js" defer></script>'


def observe(observation, method, *args, **kwargs):
    """A metadata failure must not alter a decision response or provider call."""
    try:
        return getattr(observation, method)(*args, **kwargs)
    except Exception:
        report = getattr(observation, "report_error", None)
        if report:
            report("metadata_capture_failed")
        return None


def load_gateway():
    directory = Path(__file__).resolve().parent
    path = directory / "jev_gateway_core.py"
    if not path.is_file():
        path = directory / "jev_gateway.py"
    spec = importlib.util.spec_from_file_location("jev_decision_core", path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


class ContextExecutor(ThreadPoolExecutor):
    def submit(self, fn, /, *args, **kwargs):
        return super().submit(contextvars.copy_context().run, fn, *args, **kwargs)


class ContextPool:
    def __init__(self, pool):
        self.pool = pool

    def submit(self, fn, /, *args, **kwargs):
        return self.pool.submit(contextvars.copy_context().run, fn, *args, **kwargs)

    def __getattr__(self, name):
        return getattr(self.pool, name)


class ObservedResponse:
    def __init__(self, response, observation, started, model):
        self.response, self.observation, self.started, self.model = response, observation, started, model
        self.recorded = False

    def __getattr__(self, name):
        return getattr(self.response, name)

    def __iter__(self):
        return iter(self.response)

    def __enter__(self):
        self.response.__enter__()
        return self

    def __exit__(self, kind, value, traceback):
        try:
            return self.response.__exit__(kind, value, traceback)
        finally:
            self.record("transport_error" if kind else None)

    def record(self, category=None):
        if not self.recorded:
            self.recorded = True
            observe(self.observation, "attempt", getattr(self.response, "status", None),
                    time.perf_counter() - self.started, self.model, category)

    def close(self):
        try:
            return self.response.close()
        finally:
            self.record()


def instrument(gateway):
    """Instrument this module only, never urllib or executors process-wide."""
    if getattr(gateway, "_analytics_installed", False):
        return
    gateway._analytics_installed = True
    original_open, original_backend = gateway.urlopen, gateway.selected_backend

    def selected_backend():
        backend = original_backend()
        observation = CURRENT.get()
        if observation:
            observation.row["backend"] = label(backend)
            if isinstance(backend, str) and backend.startswith(("superfluid:", "local:", "ollama:", "apple:", "clm:")):
                observation.row["model"] = label(backend.split(":", 1)[1])
        return backend

    def urlopen(request, *args, **kwargs):
        observation = CURRENT.get()
        if not observation or not hasattr(request, "get_method") or request.get_method() != "POST":
            return original_open(request, *args, **kwargs)
        model = None
        try:
            body = json.loads(request.data)
            if isinstance(body, dict):
                model = label(body.get("model"), None)
        except (ValueError, TypeError, UnicodeError, RecursionError):
            pass
        started = time.perf_counter()
        try:
            response = original_open(request, *args, **kwargs)
        except HTTPError as error:
            observe(observation, "attempt", error.code, time.perf_counter() - started, model)
            raise
        except Exception:
            observe(observation, "attempt", None, time.perf_counter() - started, model, "transport_error")
            raise
        return ObservedResponse(response, observation, started, model)

    gateway.urlopen = urlopen
    gateway.selected_backend = selected_backend
    if hasattr(gateway, "_REMOTE_POOL"):
        gateway._REMOTE_POOL = ContextPool(gateway._REMOTE_POOL)
    gateway.ThreadPoolExecutor = ContextExecutor


class PayloadReader:
    def __init__(self, stream, observation, normalizer=None):
        self.stream, self.observation, self.normalizer = stream, observation, normalizer
        self.inspected = False

    def __getattr__(self, name):
        return getattr(self.stream, name)

    def read(self, *args, **kwargs):
        raw = self.stream.read(*args, **kwargs)
        if not self.inspected:
            self.inspected = True
            observe(self.observation, "capture_body", "request", raw)
            try:
                value = json.loads(raw)
            except (ValueError, TypeError, UnicodeError, RecursionError):
                pass
            else:
                if callable(self.normalizer):
                    value = self.normalizer(value)
                observe(self.observation, "payload", value)
        return raw


def make_handler(gateway, store, *, assets=None, token=None):
    instrument(gateway)
    token = token or ""
    remote_token = token if 32 <= len(token) <= 256 and token.isascii() else ""
    roots = [Path(assets)] if assets else [Path(__file__).resolve().parent / "web", gateway.ROOT / "Resources" / "Web"]

    def sync_cache_config():
        if hasattr(gateway, "cache_settings"):
            enabled, ttl_days = gateway.cache_settings()
            store.cache_enabled = enabled
            store.cache_ttl_days = ttl_days

    sync_cache_config()

    benchmark_service = None
    benchmark_lock = threading.Lock()

    def benchmarks():
        nonlocal benchmark_service
        with benchmark_lock:
            if benchmark_service is None:
                from jev_benchmarks import BenchmarkService
                benchmark_service = BenchmarkService(gateway)
        return benchmark_service

    class AnalyticsHandler(gateway.GatewayHandler):
        _observation = None
        _observation_enqueued = False
        _cached_hit_meta = None
        _cached_hit_key = None
        _cache_candidate = None
        _request_value = None
        _cache_status = "miss"

        def _bytes(self, status, data, content_type="application/json; charset=utf-8", extra=None):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Security-Policy", CSP)
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("X-Frame-Options", "DENY")
            for key, value in (extra or {}).items():
                self.send_header(key, value)
            self.end_headers()
            self.wfile.write(data)

        def _json(self, status, value):
            self._bytes(status, json.dumps(value, ensure_ascii=False, allow_nan=False).encode())

        def _asset(self, name, content_type):
            path = next((root / name for root in roots if (root / name).is_file()), None)
            if path is None:
                self._json(503, {"error": "Analytics assets are not installed."})
            else:
                try:
                    self._bytes(200, path.read_bytes(), content_type)
                except OSError:
                    self._json(503, {"error": "Analytics assets could not be read."})

        def _authorized(self):
            hosts = self.headers.get_all("Host", [])
            if len(hosts) != 1:
                return False
            host = hosts[0]
            try:
                parsed = urlsplit("http://" + host)
                if parsed.username or parsed.password or parsed.path or parsed.query or parsed.fragment or not parsed.hostname:
                    return False
                port = parsed.port or 80
                origin = self.headers.get("Origin")
                if origin and origin not in ("http://" + host, "https://" + host):
                    return False
                if self.headers.get("Sec-Fetch-Site") == "cross-site":
                    return False
                auth = self.headers.get("Authorization", "")
                if token:
                    return bool(remote_token) and len(auth) <= 300 and hmac.compare_digest(auth.encode(), ("Bearer " + remote_token).encode())
                peer = ipaddress.ip_address(self.client_address[0])
                if getattr(peer, "ipv4_mapped", None):
                    peer = peer.ipv4_mapped
                hostname = parsed.hostname
                local_host = hostname == "localhost"
                if not local_host:
                    try:
                        local_host = ipaddress.ip_address(hostname).is_loopback
                    except ValueError:
                        pass
                forwarded = any(self.headers.get(key) for key in ("Forwarded", "X-Forwarded-For", "X-Real-IP", "X-Forwarded-Host"))
                return peer.is_loopback and local_host and port == self.server.server_port and not forwarded
            except (ValueError, UnicodeError):
                return False

        def _loopback_authorized(self):
            if self._authorized():
                return True
            if token:
                return False
            try:
                peer = ipaddress.ip_address(self.client_address[0])
                if getattr(peer, "ipv4_mapped", None):
                    peer = peer.ipv4_mapped
                if not peer.is_loopback:
                    return False
                if any(self.headers.get(key) for key in ("Forwarded", "X-Forwarded-For", "X-Real-IP", "X-Forwarded-Host")):
                    return False
                if self.headers.get("Sec-Fetch-Site") == "cross-site":
                    return False
                hosts = self.headers.get_all("Host", [])
                if len(hosts) != 1:
                    return False
                parsed = urlsplit("http://" + hosts[0])
                if parsed.username or parsed.password or parsed.path or parsed.query or parsed.fragment or not parsed.hostname:
                    return False
                origin = self.headers.get("Origin")
                if origin and origin not in ("http://" + hosts[0], "https://" + hosts[0]):
                    return False
                local_host = parsed.hostname == "localhost" or ipaddress.ip_address(parsed.hostname).is_loopback
                return local_host and parsed.port in (None, self.server.server_port)
            except (ValueError, UnicodeError):
                return False

        def do_GET(self):
            parsed = urlsplit(self.path)
            path = parsed.path
            if path == "/api/cache/stats":
                if not self._loopback_authorized():
                    self._json(401, {"error": "Cache management is restricted to localhost."})
                    return
                try:
                    sync_cache_config()
                    rate_lookup = getattr(gateway, "rate_for_model", None)
                    self._json(200, store.cache_stats(rate_lookup=rate_lookup))
                except Exception:
                    self._json(503, {"error": "Decision cache statistics are unavailable."})
                return
            if path in ("/capability-report", "/capability-report/"):
                self._asset("capability-report.html", "text/html; charset=utf-8")
                return
            if path == "/api/capability-catalog":
                if not self._authorized():
                    self._json(401, {"error": "Open on localhost or provide the configured analytics access token."})
                    return
                try:
                    from jev_model_capabilities import catalog
                except ImportError:
                    self._json(503, {"error": "Capability catalog module is not installed."})
                    return
                self._json(200, catalog(gateway))
                return
            if path in ("/benchmarks", "/benchmarks/"):
                self._asset("benchmarks.html", "text/html; charset=utf-8")
                return
            if path.startswith("/api/benchmarks"):
                self._benchmark_api(path, parsed.query)
                return
            if path in ("/analytics", "/analytics/"):
                self._asset("analytics.html", "text/html; charset=utf-8")
                return
            if path == "/analytics/portal.js":
                self._asset("analytics-portal.js", "text/javascript; charset=utf-8")
                return
            if path.startswith("/api/analytics"):
                if not self._authorized():
                    self._json(401, {"error": "Open analytics on localhost on the service Mac, or provide the configured analytics access token."})
                    return
                if path == "/api/analytics/health":
                    self._json(200, store.health())
                    return
                if path.startswith("/api/analytics/payloads/"):
                    try:
                        result = store.payload_detail(path.removeprefix("/api/analytics/payloads/"))
                        self._json(404 if result["status"] == "not_found" else 200, result)
                    except ValueError as error:
                        self._json(400, {"error": str(error)})
                    except Exception:
                        self._json(503, {"error": "Payloads could not be read."})
                    return
                if path not in ("/api/analytics", "/api/analytics/export.csv"):
                    self._json(404, {"error": "Not found"})
                    return
                try:
                    params = parse_qs(parsed.query, keep_blank_values=True, max_num_fields=32)
                    if any(len(values) != 1 for values in params.values()):
                        raise ValueError("Duplicate filters are not supported.")
                    params = {key: values[0] for key, values in params.items()}
                    if store.health()["status"] in ("disabled", "error"):
                        self._json(503, {"error": "Analytics recording is disabled or unavailable.", "health": store.health()})
                        return
                    rate_lookup = getattr(gateway, "rate_for_model", None)
                    result = store.query(params, export=path.endswith(".csv"), rate_lookup=rate_lookup)
                    if isinstance(result, str):
                        self._bytes(200, result.encode("utf-8-sig"), "text/csv; charset=utf-8",
                                    {"Content-Disposition": 'attachment; filename="jev-service-calls.csv"'})
                    else:
                        self._json(200, result)
                except ValueError as error:
                    self._json(400, {"error": str(error)})
                except Exception:
                    self._json(503, {"error": "Analytics could not be read. Decision requests are unaffected.", "health": store.health()})
                return
            if path in ("/", "/index.html", "/landing.html", "/workbench", "/workbench.html"):
                page = gateway.workbench_path() if path.startswith("/workbench") else gateway.landing_path()
                if page:
                    try:
                        data = page.read_bytes()
                        if b"/analytics/portal.js" not in data:
                            data = data.replace(b"</body>", NAV_SCRIPT + b"</body>") if b"</body>" in data else data + NAV_SCRIPT
                        self._bytes(200, data, "text/html; charset=utf-8")
                    except OSError:
                        self._json(503, {"error": "JEV portal could not be read."})
                    return
            super().do_GET()

        def send_response(self, code, message=None):
            if self._observation:
                self._observation.row["http_status"] = code
            return super().send_response(code, message)

        def _finalize_and_enqueue_observation(self, *, disconnected=False, unexpected=False):
            obs = self._observation
            if not obs:
                return
            if self._observation_enqueued and not disconnected and not unexpected:
                return
            self._observation_enqueued = True
            observe(obs, "finish", disconnected=disconnected, unexpected=unexpected)
            if self._cached_hit_meta is not None and not disconnected and not unexpected:
                cached_model, avoided_in, avoided_out, avoided_ms = self._cached_hit_meta
                obs.row["outcome"] = "cache_hit"
                obs.row["model"] = label(cached_model) if cached_model and cached_model != "unknown" else obs.row["model"]
                obs.row["input_tokens"] = avoided_in
                obs.row["output_tokens"] = avoided_out
                if avoided_ms > 0:
                    obs.row["duration_ms"] = round(avoided_ms, 3)
            try:
                store.enqueue(obs.row, obs.attempts, obs.bodies)
            except Exception:
                store.lost("request_metadata_failed")

        def send_json(self, status, value, headers=None):
            out_headers = dict(headers) if headers else {}
            if self._observation:
                self._observation.row["http_status"] = status
                fallback_backend = out_headers.get("X-JEV-Fallback")
                if isinstance(fallback_backend, str) and fallback_backend:
                    self._observation.row["backend"] = label(fallback_backend)
                    if store.cache_enabled and not self.headers.get("X-JEV-No-Cache") and self._request_value is not None:
                        self._cache_candidate = (decision_cache_key(self._request_value, fallback_backend), fallback_backend)
                    else:
                        self._cache_candidate = None
                if 200 <= status < 300 and "X-JEV-Cache" not in out_headers:
                    out_headers["X-JEV-Cache"] = self._cache_status
                observe(self._observation, "response", status, value)
                try:
                    observe(self._observation, "capture_body", "response", json.dumps(value, ensure_ascii=False).encode("utf-8"))
                except Exception:
                    store.lost("payload_capture_failed")
                self._maybe_cache_response(status, value)
                if self._cached_hit_key is not None:
                    try:
                        store.cache_touch(self._cached_hit_key)
                    except Exception:
                        pass
                # Finalize and enqueue the observation BEFORE writing HTTP response bytes
                # so an immediate follow-up GET /api/analytics or /api/cache/stats never races finally.
                self._finalize_and_enqueue_observation()
            return super().send_json(status, value, out_headers or None)

        def _maybe_cache_response(self, status, value):
            """Store a complete response before it reaches the client, so an
            identical follow-up can never race this write."""
            candidate, self._cache_candidate = self._cache_candidate, None
            row = self._observation.row if self._observation else {}
            if not candidate or status != 200 or not isinstance(value, dict) or value.get("complete") is False:
                return
            if not row.get("fields_requested") or row.get("fields_completed") != row.get("fields_requested"):
                return
            try:
                # Remember what the live call cost (tokens, provider time) so
                # each future cache hit can report the avoided spend.
                avoided_ms = sum(a.get("duration_ms") or 0 for a in self._observation.attempts)
                if avoided_ms <= 0 and self._observation:
                    avoided_ms = round((time.perf_counter() - self._observation.clock) * 1000, 3)
                store.cache_store(candidate[0], candidate[1], row.get("model"),
                                  json.dumps(value, ensure_ascii=False),
                                  input_tokens=row.get("input_tokens") or 0,
                                  output_tokens=row.get("output_tokens") or 0,
                                  duration_ms=avoided_ms)
            except Exception:
                pass

        def end_headers(self):
            if self._observation:
                self.send_header("X-JEV-Request-ID", self._observation.row["request_id"])
            return super().end_headers()

        def _benchmark_api(self, path, query="", mutation=False):
            if not self._authorized():
                self._json(401, {"error": "Benchmark access requires localhost or the configured analytics token."})
                return
            try:
                service = benchmarks()
                parts = path.removeprefix("/api/benchmarks").strip("/").split("/")
                if mutation:
                    if self.headers.get("Content-Type", "").split(";", 1)[0].strip() != "application/json":
                        raise ValueError("Use application/json for benchmark requests.")
                    length = int(self.headers.get("Content-Length", "0"))
                    if not 0 < length <= 65536:
                        raise ValueError("Benchmark request size must be 1–65536 bytes.")
                    body = json.loads(self.rfile.read(length))
                    if not isinstance(body, dict):
                        raise ValueError("Expected a JSON object.")
                    if parts == ["runs"]:
                        result = service.start(body)
                    elif len(parts) == 3 and parts[0] == "runs" and parts[2] in ("cancel", "resume"):
                        result = getattr(service, parts[2])(parts[1])
                    else:
                        self._json(404, {"error": "Not found"})
                        return
                elif parts == ["catalog"]:
                    result = service.catalog()
                elif parts == ["profiles"]:
                    result = service.profiles()
                elif parts == ["runs"]:
                    result = service.list_runs()
                elif len(parts) == 2 and parts[0] == "runs":
                    result = service.get_run(parts[1])
                elif len(parts) == 3 and parts[0] == "runs" and parts[2] == "export":
                    params = parse_qs(query, max_num_fields=4)
                    formats = params.get("format", ["json"])
                    if len(formats) != 1 or formats[0] not in ("json", "csv"):
                        raise ValueError("Choose JSON or CSV export.")
                    result = service.export(parts[1], formats[0])
                    if isinstance(result, (str, bytes)):
                        mime = "text/csv" if formats[0] == "csv" else "application/json"
                        self._bytes(200, result.encode() if isinstance(result, str) else result, mime + "; charset=utf-8")
                        return
                else:
                    self._json(404, {"error": "Not found"})
                    return
                self._json(200, result)
            except (ValueError, KeyError) as error:
                self._json(400, {"error": str(error)})
            except Exception:
                self._json(503, {"error": "Benchmark service is unavailable. Decision requests are unaffected."})

        def _cache_api_post(self, path):
            if not self._loopback_authorized():
                self._json(401, {"error": "Cache management is restricted to localhost."})
                return
            try:
                length = int(self.headers.get("Content-Length", "0") or 0)
            except ValueError:
                self._json(400, {"error": "Invalid Content-Length."})
                return
            if length < 0 or length > 65536:
                self._json(400, {"error": "Cache management payload must be at most 65536 bytes."})
                return
            raw = self.rfile.read(length) if length > 0 else b""
            if path == "/api/cache/clear":
                try:
                    sync_cache_config()
                    self._json(200, store.cache_clear())
                except Exception:
                    self._json(503, {"error": "Decision cache could not be cleared."})
                return
            if path == "/api/cache/config":
                try:
                    body = json.loads(raw.decode("utf-8")) if raw else {}
                except (ValueError, UnicodeError):
                    self._json(400, {"error": "Request body must be valid UTF-8 JSON."})
                    return
                if not isinstance(body, dict):
                    self._json(400, {"error": "Expected a JSON object."})
                    return
                updates = {}
                if "enabled" in body and body["enabled"] is not None:
                    if not isinstance(body["enabled"], bool):
                        self._json(400, {"error": "'enabled' must be a boolean."})
                        return
                    updates["decision_cache_enabled"] = body["enabled"]
                ttl_val = body.get("ttl_days", body.get("ttlDays"))
                if ("ttl_days" in body or "ttlDays" in body) and ttl_val is not None:
                    if isinstance(ttl_val, bool) or not isinstance(ttl_val, int) or not 1 <= ttl_val <= 365:
                        self._json(400, {"error": "'ttl_days' must be an integer between 1 and 365."})
                        return
                    updates["decision_cache_ttl_days"] = ttl_val
                try:
                    if updates:
                        gateway.update_settings(updates)
                    sync_cache_config()
                    self._json(200, {
                        "enabled": bool(store.cache_enabled),
                        "ttl_days": int(store.cache_ttl_days),
                        "max_rows": int(store.cache_max_rows),
                    })
                except Exception:
                    self._json(503, {"error": "Cache configuration could not be saved."})
                return
            self._json(404, {"error": "Not found"})

        def do_POST(self):
            path = urlsplit(self.path).path
            if path in ("/api/cache/clear", "/api/cache/config") or path.startswith("/api/cache/"):
                return self._cache_api_post(path)
            if path.startswith("/api/benchmarks"):
                return self._benchmark_api(path, mutation=True)
            if path not in ("/v1/decision", "/v1/decision/local") or not store.enabled:
                return super().do_POST()
            sync_cache_config()
            no_cache = bool(self.headers.get("X-JEV-No-Cache"))
            self._cache_status = "bypass" if no_cache else "miss"
            self._request_value = None
            target = None
            try:
                if path == "/v1/decision/local":
                    target = self.local_target
                elif self.headers.get("X-JEV-Route", "").lower() == "service":
                    target = self.service_target
            except gateway.GatewayError as error:
                return self.send_json(error.status, {"error": error.message})
            # Decision replay cache: an identical request to the same backend is
            # answered from the local store. Any cache trouble falls through to
            # the live path and never alters a decision response.
            request_value = cache_key = cached = preread = cache_backend = None
            if store.cache_enabled and not no_cache:
                try:
                    length = int(self.headers.get("Content-Length", "0") or 0)
                    if 0 < length <= PAYLOAD_BODY_LIMIT:
                        preread = self.rfile.read(length)
                        value = json.loads(preread)
                        if hasattr(gateway, "normalize_decision_payload"):
                            value = gateway.normalize_decision_payload(value)
                        if isinstance(value, dict) and isinstance(value.get("schema"), dict) and isinstance(value.get("contexts"), list):
                            request_value = value
                            self._request_value = value
                            cache_backend = target["backend_id"] if target else gateway.selected_backend()
                            if target:
                                scope = f"{cache_backend}@{target['digest']}" if target.get("digest") else cache_backend
                            elif hasattr(gateway, "resolve_cache_scope"):
                                scope = gateway.resolve_cache_scope(cache_backend)
                            else:
                                scope = cache_backend
                            if scope:
                                cache_key = decision_cache_key(value, scope)
                                cached = store.cache_lookup(cache_key)
                except Exception:
                    request_value = cache_key = cached = None
            try:
                observation = Observation(self.headers)
                if target:
                    observation.row.update(backend=label(target["backend_id"]), model=label(target["model"]))
                observation.report_error = store.lost
                store.enqueue(observation.row)
            except Exception:
                store.lost("request_metadata_failed")
                if preread is not None:
                    self.rfile = io.BytesIO(preread)
                return super().do_POST()
            self._observation = observation
            self._observation_enqueued = False
            self._cached_hit_meta = None
            self._cached_hit_key = None
            context_token = CURRENT.set(observation)
            original = self.rfile
            self.rfile = PayloadReader(
                io.BytesIO(preread) if preread is not None else original,
                observation,
                normalizer=getattr(gateway, "normalize_decision_payload", None),
            )
            disconnected = unexpected = False
            try:
                if cached is not None:
                    cached_response, cached_model, avoided_in, avoided_out, avoided_ms = cached
                    if cache_backend:
                        observation.row["backend"] = label(cache_backend)
                    if cached_model and cached_model != "unknown":
                        observation.row["model"] = label(cached_model)
                    if preread is not None:
                        observe(observation, "capture_body", "request", preread)
                        if request_value is not None:
                            observe(observation, "payload", request_value)
                    if avoided_in == 0 and avoided_out == 0 and preread is not None:
                        # Entries created before avoided-cost metrics existed carry
                        # none; estimate from the request itself, which is exactly
                        # what the live call would have sent (~4 bytes per token).
                        avoided_in = len(preread) // 4
                        observation.row["estimated"] = 1
                    value = json.loads(cached_response)
                    if isinstance(value, dict) and value.get("cached") is not True:
                        value["cached"] = True
                    self._cached_hit_meta = (cached_model, avoided_in, avoided_out, avoided_ms)
                    self._cached_hit_key = cache_key
                    hit_headers = {"X-JEV-Cache": "hit"}
                    if cache_backend:
                        hit_headers["X-JEV-Backend"] = cache_backend
                    self.send_json(200, value, headers=hit_headers)
                    return
                if cache_key is not None:
                    # A complete response is cached as it is produced (send_json),
                    # never after the client may already have read it.
                    self._cache_candidate = (cache_key, cache_backend)
                return super().do_POST()
            except (BrokenPipeError, ConnectionResetError):
                disconnected = True
                raise
            except Exception:
                unexpected = True
                raise
            finally:
                self.rfile = original
                CURRENT.reset(context_token)
                self._finalize_and_enqueue_observation(disconnected=disconnected, unexpected=unexpected)
                self._observation = None
                self._observation_enqueued = False
                self._cached_hit_meta = None
                self._cached_hit_key = None
                self._request_value = None
                self._cache_candidate = None
                self._cache_status = "miss"

    return AnalyticsHandler


def main():
    gateway = load_gateway()

    def setting(name, default, minimum, maximum):
        try:
            return max(minimum, min(int(os.environ.get(name, default)), maximum))
        except ValueError:
            gateway.log(f"Invalid {name}; using default {default}.")
            return default

    default_data_dir = getattr(gateway, "DATA_DIR", Path.home() / "Library/Application Support/JEV Menu Bar")
    data_dir = Path(os.environ.get("JEV_DATA_DIR", default_data_dir)).expanduser()
    path = os.environ.get("JEV_ANALYTICS_DB", str(data_dir / "analytics/requests.sqlite3"))
    store = AnalyticsStore(path, enabled=os.environ.get("JEV_ANALYTICS_ENABLED", "1") != "0",
                           retention_days=setting("JEV_ANALYTICS_RETENTION_DAYS", 30, 1, 365),
                           max_rows=setting("JEV_ANALYTICS_MAX_ROWS", 100000, 1, 1000000),
                           log=gateway.log)
    handler = make_handler(gateway, store, token=os.environ.get("JEV_ANALYTICS_TOKEN"))
    try:
        server = gateway.GatewayServer((gateway.GATEWAY_HOST, gateway.GATEWAY_PORT), handler)
    except OSError:
        store.close()
        raise
    gateway.log(f"gateway listening on {gateway.GATEWAY_HOST}:{gateway.GATEWAY_PORT}; analytics {store.health()['status']}")
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
        store.close()
        gateway.log("gateway stopped")


if __name__ == "__main__":
    main()
