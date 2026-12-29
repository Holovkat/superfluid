import Darwin
import Foundation

public enum SystemMemorySampler {
    public static func sample(now: Date = Date()) -> SystemMemorySnapshot {
        let totalBytes = readTotalMemoryBytes()
        let pressureRaw = readMemoryPressureLevel()
        let pressure = MemoryPressureLevel(rawKernelValue: pressureRaw)

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()
        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(hostPort, HOST_VM_INFO64, rebound, &count)
            }
        }
        var pageSizeValue: vm_size_t = 0
        host_page_size(hostPort, &pageSizeValue)
        mach_port_deallocate(mach_task_self_, hostPort)

        guard result == KERN_SUCCESS else {
            return SystemMemorySnapshot(
                timestamp: now,
                totalBytes: totalBytes,
                usedBytes: 0,
                activeBytes: 0,
                wiredBytes: 0,
                compressedBytes: 0,
                pressureLevel: pressure
            )
        }

        let pageSize = UInt64(pageSizeValue > 0 ? pageSizeValue : 16_384)
        let active = UInt64(vmStats.active_count) * pageSize
        let wired = UInt64(vmStats.wire_count) * pageSize
        let compressed = UInt64(vmStats.compressor_page_count) * pageSize
        // Activity Monitor's "Memory Used" is approximately app memory (internal - purgeable) + wired + compressed,
        // and active + wired + compressed tracks real resident pressure cleanly.
        let used = min(totalBytes, active + wired + compressed)

        return SystemMemorySnapshot(
            timestamp: now,
            totalBytes: totalBytes,
            usedBytes: used,
            activeBytes: active,
            wiredBytes: wired,
            compressedBytes: compressed,
            pressureLevel: pressure
        )
    }

    public static func readTotalMemoryBytes() -> UInt64 {
        var size: UInt64 = 0
        var length = MemoryLayout<UInt64>.size
        if sysctlbyname("hw.memsize", &size, &length, nil, 0) == 0 {
            return size
        }
        return ProcessInfo.processInfo.physicalMemory
    }

    public static func readMemoryPressureLevel() -> Int32 {
        var level: Int32 = 1
        var length = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &length, nil, 0) == 0 {
            return level
        }
        return 1
    }

    /// Queries live `ps` table to detect any running `superfluid serve` process and its worker RSS.
    public static func inspectRunningServer(targetHost: String, targetPort: Int) -> AdoptedProcessInfo? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-ax", "-o", "pid=,ppid=,rss=,command="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard task.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else {
                return nil
            }
            return ProcessAdoptionParser.parsePSOutput(text, targetHost: targetHost, targetPort: targetPort)
        } catch {
            return nil
        }
    }
}
