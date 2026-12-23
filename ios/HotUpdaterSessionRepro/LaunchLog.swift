import Foundation

/// Prints `<event> <ms since the process started> <thread>` to stdout.
enum LaunchLog {
  private static let processStart: Double = {
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    sysctl(&mib, u_int(mib.count), &info, &size, nil, 0)
    let start = info.kp_proc.p_starttime
    return Double(start.tv_sec) + Double(start.tv_usec) / 1_000_000
  }()

  static func write(_ event: String) {
    let ms = Int((Date().timeIntervalSince1970 - processStart) * 1000)
    print("\(event) \(ms) \(Thread.isMainThread ? "main" : "background")")
    fflush(stdout)
  }
}
