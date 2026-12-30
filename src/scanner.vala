namespace Harbor {
    public class ActiveService : GLib.Object {
        public uint16 port { get; set; }
        public int pid { get; set; }
        public string runtime { get; set; }
        public string command { get; set; }
        public uint64 memory { get; set; }
        public uint64 uptime { get; set; }
        public string status { get; set; }

        public ActiveService (
            uint16 port,
            int pid,
            string runtime,
            string command,
            uint64 memory,
            uint64 uptime,
            string status
        ) {
            Object (
                port: port,
                pid: pid,
                runtime: runtime,
                command: command,
                memory: memory,
                uptime: uptime,
                status: status
            );
        }
    }

    public class Scanner {
        public static GLib.GenericArray<ActiveService> scan_active_services () {
            var socket_owners = new GLib.HashTable<uint64?, ActiveService> (int64_hash, int64_equal);

            uint64 page_size = (uint64) Posix.sysconf (Posix._SC_PAGESIZE);
            uint64 ticks_per_sec = (uint64) Posix.sysconf (Posix._SC_CLK_TCK);
            uint64 boot_time = read_boot_time ();
            uint64 now_seconds = (uint64) (GLib.get_real_time () / 1000000);

            try {
                var proc_dir = GLib.Dir.open ("/proc");
                string? name = null;

                while ((name = proc_dir.read_name ()) != null) {
                    if (!is_numeric (name)) continue;

                    int pid = int.parse (name);
                    var service = read_process_info (pid, page_size, ticks_per_sec, boot_time, now_seconds);
                    if (service == null) continue;

                    string fd_path = @"/proc/$pid/fd";
                    try {
                        var fd_dir = GLib.Dir.open (fd_path);
                        string? fd_name = null;

                        while ((fd_name = fd_dir.read_name ()) != null) {
                            char[] buf = new char[256];
                            ssize_t len = Posix.readlink (@"$fd_path/$fd_name", buf);
                            if (len <= 0) continue;

                            buf[len] = '\0';
                            string target = (string) buf;
                            if (target.has_prefix ("socket:[") && target.has_suffix ("]")) {
                                uint64 inode = uint64.parse (target.substring (8, target.length - 9));
                                socket_owners.insert (inode, service);
                            }
                        }
                    } catch (GLib.FileError e) {
                        continue;
                    }
                }
            } catch (GLib.FileError e) {
                warning ("Failed to open /proc: %s", e.message);
            }

            var services = new GLib.GenericArray<ActiveService> ();
            var seen_ports = new GLib.HashTable<uint, bool> (direct_hash, direct_equal);

            parse_tcp_file ("/proc/net/tcp", false, socket_owners, seen_ports, services);
            parse_tcp_file ("/proc/net/tcp6", true, socket_owners, seen_ports, services);

            services.sort ((a, b) => {
                return (int) a.port - (int) b.port;
            });

            return services;
        }

        private static ActiveService? read_process_info (
            int pid,
            uint64 page_size,
            uint64 ticks_per_sec,
            uint64 boot_time,
            uint64 now_seconds
        ) {
            string stat_content;
            try {
                GLib.FileUtils.get_contents (@"/proc/$pid/stat", out stat_content);
            } catch (GLib.FileError e) {
                return null;
            }

            int comm_start = stat_content.index_of_char ('(');
            int comm_end = stat_content.last_index_of_char (')');
            if (comm_start == -1 || comm_end == -1 || comm_end <= comm_start) {
                return null;
            }

            string runtime = stat_content.substring (comm_start + 1, comm_end - comm_start - 1);
            string[] fields = stat_content.substring (comm_end + 2).strip ().split (" ");
            if (fields.length < 22) return null;

            string state_code = fields[0];
            uint64 starttime = uint64.parse (fields[19]);
            uint64 rss = uint64.parse (fields[21]);

            uint64 start_sec = boot_time + (starttime / ticks_per_sec);
            uint64 uptime = (now_seconds > start_sec) ? (now_seconds - start_sec) : 0;

            string cmdline = read_cmdline (pid, runtime);

            return new ActiveService (
                0,
                pid,
                runtime,
                cmdline,
                rss * page_size,
                uptime,
                format_state (state_code)
            );
        }

        private static void parse_tcp_file (
            string path,
            bool is_ipv6,
            GLib.HashTable<uint64?, ActiveService> socket_owners,
            GLib.HashTable<uint, bool> seen_ports,
            GLib.GenericArray<ActiveService> services
        ) {
            string content;
            try {
                GLib.FileUtils.get_contents (path, out content);
            } catch (GLib.FileError e) {
                return;
            }

            string[] lines = content.split ("\n");
            for (int i = 1; i < lines.length; i++) {
                string line = lines[i].strip ();
                if (line == "") continue;

                string[] parts = GLib.Regex.split_simple ("\\s+", line);
                if (parts.length < 10) continue;

                string state = parts[3];
                if (state != "0A") continue;

                string[] addr_port = parts[1].split (":");
                if (addr_port.length != 2) continue;

                string ip_hex = addr_port[0];
                bool is_local = is_ipv6
                    ? (ip_hex == "00000000000000000000000000000000" ||
                       ip_hex == "00000000000000000000000001000000")
                    : (ip_hex == "00000000" || ip_hex == "0100007F");

                if (!is_local) continue;

                uint16 port = (uint16) uint.parse (addr_port[1], 16);
                if (seen_ports.contains (port)) continue;

                uint64 inode = uint64.parse (parts[9]);
                var owner = socket_owners.lookup (inode);
                if (owner != null) {
                    seen_ports.insert (port, true);
                    services.add (new ActiveService (
                        port,
                        owner.pid,
                        owner.runtime,
                        owner.command,
                        owner.memory,
                        owner.uptime,
                        owner.status
                    ));
                }
            }
        }

        private static string read_cmdline (int pid, string fallback) {
            uint8[] data;
            try {
                GLib.FileUtils.get_data (@"/proc/$pid/cmdline", out data);
                if (data.length == 0) return fallback;

                var builder = new GLib.StringBuilder ();
                for (int i = 0; i < data.length; i++) {
                    if (data[i] == 0) {
                        if (i + 1 < data.length) builder.append_c (' ');
                    } else {
                        builder.append_c ((char) data[i]);
                    }
                }
                string result = builder.str.strip ();
                return result != "" ? result : fallback;
            } catch (GLib.FileError e) {
                return fallback;
            }
        }

        private static uint64 read_boot_time () {
            string content;
            try {
                GLib.FileUtils.get_contents ("/proc/stat", out content);
                foreach (string line in content.split ("\n")) {
                    if (line.has_prefix ("btime ")) {
                        return uint64.parse (line.substring (6).strip ());
                    }
                }
            } catch (GLib.FileError e) {}
            return 0;
        }

        private static bool is_numeric (string s) {
            for (int i = 0; i < s.length; i++) {
                if (!s[i].isdigit ()) return false;
            }
            return s.length > 0;
        }

        private static string format_state (string code) {
            switch (code) {
                case "R": return "Running";
                case "S": return "Sleeping";
                case "D": return "Disk Sleep";
                case "Z": return "Zombie";
                case "T": return "Stopped";
                case "t": return "Tracing";
                default:  return "Unknown";
            }
        }
    }
}
