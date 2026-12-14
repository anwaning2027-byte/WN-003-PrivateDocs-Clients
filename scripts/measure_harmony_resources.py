"""Measure filesystem and memory use while preparing or building an unsigned HAP on Linux."""

import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


def volumes(paths):
    distinct = {}
    for path in paths:
        distinct.setdefault(path.stat().st_dev, path)
    return list(distinct.values())


def disk_bytes(paths):
    available = {}
    for path in paths:
        stats = os.statvfs(path)
        available[str(path)] = stats.f_bavail * stats.f_frsize
    return available


def mem_available_bytes():
    for line in Path("/proc/meminfo").read_text().splitlines():
        if line.startswith("MemAvailable:"):
            return int(line.split()[1]) * 1024
    raise RuntimeError("MemAvailable is missing from /proc/meminfo")


def cgroup_usage_file():
    for line in Path("/proc/self/cgroup").read_text().splitlines():
        if line.startswith("0::"):
            group = line.removeprefix("0::").lstrip("/")
            return Path("/sys/fs/cgroup") / group / "memory.current"
    return None


def measure(command, paths):
    paths = volumes(paths)
    initial = disk_bytes(paths)
    minimum_disk = initial.copy()
    initial_mem = mem_available_bytes()
    minimum_mem = initial_mem
    cgroup_usage = cgroup_usage_file()
    peak_cgroup = None
    started = time.monotonic()

    with subprocess.Popen(command, start_new_session=True) as process:
        try:
            while True:
                status = process.poll()
                for volume, available in disk_bytes(paths).items():
                    minimum_disk[volume] = min(minimum_disk[volume], available)
                minimum_mem = min(minimum_mem, mem_available_bytes())
                if cgroup_usage and cgroup_usage.is_file():
                    current = int(cgroup_usage.read_text().strip())
                    peak_cgroup = max(peak_cgroup or 0, current)
                if status is not None:
                    break
                time.sleep(1)
        finally:
            if process.poll() is None:
                try:
                    os.killpg(process.pid, signal.SIGTERM)
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
                    process.wait()
                except ProcessLookupError:
                    process.wait()

    result = {
        "elapsed_s": round(time.monotonic() - started, 2),
        "exit_code": status,
        "sample_interval_s": 1,
        "disk": {
            key: {
                "initial_available_bytes": value,
                "minimum_available_bytes": minimum_disk[key],
                "peak_delta_bytes": value - minimum_disk[key],
            }
            for key, value in initial.items()
        },
        "host_initial_available_memory_bytes": initial_mem,
        "host_minimum_available_memory_bytes": minimum_mem,
        "cgroup_maximum_sampled_memory_current_bytes": peak_cgroup,
    }
    print(json.dumps(result, indent=2), flush=True)
    return status if status >= 0 else 128 - status


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--path", type=Path, action="append", required=True,
                        help="existing directory on each filesystem to monitor")
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    if not command:
        parser.error("pass the Linux command after --")
    if sys.platform != "linux":
        parser.error("run the resource measurement wrapper on Linux")
    raise SystemExit(measure(command, args.path))


if __name__ == "__main__":
    main()
