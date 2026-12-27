use procfs::net::{TcpState, tcp, tcp6};
use procfs::process::{FDTarget, all_processes};
use std::collections::{HashMap, HashSet};
use std::net::IpAddr;
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Debug, Clone, PartialEq)]
pub struct ActiveService {
    pub port: u16,
    pub pid: i32,
    pub runtime: String,
    pub command: String,
    pub memory: u64,
    pub uptime: u64,
    pub status: String,
}

pub fn scan_active_services() -> Vec<ActiveService> {
    let mut socket_owners: HashMap<u64, ActiveService> = HashMap::new();

    let page_size = procfs::page_size();
    let ticks_per_sec = procfs::ticks_per_second();
    let boot_time = procfs::boot_time_secs().unwrap_or(0);
    let now_seconds = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);

    for process in all_processes().into_iter().flatten().flatten() {
        let Ok(stats) = process.stat() else { continue };
        let Ok(open_files) = process.fd() else {
            continue;
        };

        let runtime = stats.comm.clone();
        
        let service = ActiveService {
            port: 0,
            pid: process.pid(),
            command: process
                .cmdline()
                .map(|args| args.join(" "))
                .unwrap_or_else(|_| runtime.clone()),
            runtime,
            memory: stats.rss * page_size,
            uptime: now_seconds.saturating_sub(boot_time + stats.starttime / ticks_per_sec),
            status: stats
                .state()
                .map(|state| format!("{state:?}"))
                .unwrap_or_else(|_| "Unknown".to_string()),
        };

        for fd in open_files.flatten() {
            if let FDTarget::Socket(inode) = fd.target {
                socket_owners.insert(inode, service.clone());
            }
        }
    }

    let mut services = Vec::new();
    let mut seen_ports = HashSet::new();

    let sockets = tcp()
        .unwrap_or_default()
        .into_iter()
        .chain(tcp6().unwrap_or_default());

    for socket in sockets {
        if socket.state != TcpState::Listen {
            continue;
        }

        let is_local = match socket.local_address.ip() {
            IpAddr::V4(ip) => ip.is_loopback() || ip.is_unspecified(),
            IpAddr::V6(ip) => ip.is_loopback() || ip.is_unspecified(),
        };
        let port = socket.local_address.port();

        if !is_local || !seen_ports.insert(port) {
            continue;
        }

        if let Some(mut service) = socket_owners.get(&socket.inode).cloned() {
            service.port = port;
            services.push(service);
        }
    }

    services.sort_by_key(|s| s.port);
    services
}
