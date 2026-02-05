/**
 * Nimbi Cloud Dashboard - Live Data Integration
 * Add this script to your dashboard HTML
 */

const API_BASE = '/api';  // Uses same domain via nginx proxy

// Format bytes to human readable
function formatBytes(bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    let i = 0;
    while (bytes >= 1024 && i < units.length - 1) {
        bytes /= 1024;
        i++;
    }
    return `${bytes.toFixed(1)} ${units[i]}`;
}

// Format timestamp to relative time
function timeAgo(timestamp) {
    const seconds = Math.floor((new Date() - new Date(timestamp)) / 1000);
    if (seconds < 60) return 'just now';
    if (seconds < 3600) return `${Math.floor(seconds / 60)}m ago`;
    if (seconds < 86400) return `${Math.floor(seconds / 3600)}h ago`;
    return `${Math.floor(seconds / 86400)}d ago`;
}

// Update dashboard elements with data
function updateDashboard(data) {
    // Bot status
    const botStatus = document.querySelector('[data-bot-status]');
    if (botStatus) {
        botStatus.textContent = data.bot.status === 'online' ? 'Online' : 'Offline';
        botStatus.className = data.bot.status === 'online' ? 'status-online' : 'status-offline';
    }

    const botPlatform = document.querySelector('[data-bot-platform]');
    if (botPlatform) {
        botPlatform.textContent = `Connected to ${data.bot.platform}`;
    }

    const commandsToday = document.querySelector('[data-commands-today]');
    if (commandsToday) {
        commandsToday.textContent = data.bot.commands_today;
    }

    // VPS status
    const vpsStatus = document.querySelector('[data-vps-status]');
    if (vpsStatus) {
        vpsStatus.textContent = data.vps.status === 'online' ? 'Online' : 'Offline';
        vpsStatus.className = data.vps.status === 'online' ? 'status-online' : 'status-offline';
    }

    const vpsUptime = document.querySelector('[data-vps-uptime]');
    if (vpsUptime) {
        vpsUptime.textContent = data.vps.uptime;
    }

    // System stats
    const cpuUsage = document.querySelector('[data-cpu-usage]');
    if (cpuUsage) {
        cpuUsage.textContent = `${data.system.cpu_percent.toFixed(1)}%`;
    }

    const memoryUsage = document.querySelector('[data-memory-usage]');
    if (memoryUsage) {
        memoryUsage.textContent = `${data.system.memory_percent.toFixed(1)}%`;
    }

    const diskUsage = document.querySelector('[data-disk-usage]');
    if (diskUsage) {
        diskUsage.textContent = `${data.system.disk_percent.toFixed(1)}%`;
    }

    // SSH tunnels
    const sshStatus = document.querySelector('[data-ssh-status]');
    if (sshStatus) {
        sshStatus.textContent = data.ssh_tunnels.status === 'connected' ? 'Connected' : 'Disconnected';
        sshStatus.className = data.ssh_tunnels.status === 'connected' ? 'status-online' : 'status-offline';
    }

    const sshCount = document.querySelector('[data-ssh-count]');
    if (sshCount) {
        sshCount.textContent = `${data.ssh_tunnels.count} active tunnel${data.ssh_tunnels.count !== 1 ? 's' : ''}`;
    }

    // Recent activity
    const activityList = document.querySelector('[data-activity-list]');
    if (activityList && data.recent_activity) {
        if (data.recent_activity.length === 0) {
            activityList.innerHTML = '<div class="activity-empty">No recent activity</div>';
        } else {
            activityList.innerHTML = data.recent_activity.map(activity => `
                <div class="activity-item">
                    <span class="activity-type">${activity.type}</span>
                    <span class="activity-command">${escapeHtml(activity.command || '')}</span>
                    <span class="activity-time">${timeAgo(activity.timestamp)}</span>
                </div>
            `).join('');
        }
    }

    // Last updated timestamp
    const lastUpdated = document.querySelector('[data-last-updated]');
    if (lastUpdated) {
        lastUpdated.textContent = `Last updated: ${new Date().toLocaleTimeString()}`;
    }
}

// Escape HTML to prevent XSS
function escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
}

// Fetch dashboard data
async function fetchDashboardData() {
    try {
        const response = await fetch(`${API_BASE}/dashboard`);
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const data = await response.json();
        updateDashboard(data);
        return true;
    } catch (error) {
        console.error('Failed to fetch dashboard data:', error);
        // Show error state
        const statusElements = document.querySelectorAll('[class*="status-"]');
        statusElements.forEach(el => el.textContent = 'Error');
        return false;
    }
}

// Setup Server-Sent Events for real-time updates
function setupSSE() {
    const eventSource = new EventSource(`${API_BASE}/stream`);

    eventSource.onmessage = (event) => {
        try {
            const data = JSON.parse(event.data);
            // Update quick stats from SSE
            const cpuUsage = document.querySelector('[data-cpu-usage]');
            if (cpuUsage) cpuUsage.textContent = `${data.cpu_percent.toFixed(1)}%`;

            const memoryUsage = document.querySelector('[data-memory-usage]');
            if (memoryUsage) memoryUsage.textContent = `${data.memory_percent.toFixed(1)}%`;

            const commandsToday = document.querySelector('[data-commands-today]');
            if (commandsToday) commandsToday.textContent = data.commands_today;

            const vpsUptime = document.querySelector('[data-vps-uptime]');
            if (vpsUptime) vpsUptime.textContent = data.uptime;

            const sshCount = document.querySelector('[data-ssh-count]');
            if (sshCount) sshCount.textContent = `${data.ssh_tunnels} active tunnel${data.ssh_tunnels !== 1 ? 's' : ''}`;

        } catch (e) {
            console.error('SSE parse error:', e);
        }
    };

    eventSource.onerror = () => {
        console.log('SSE connection lost, falling back to polling');
        eventSource.close();
        // Fall back to polling every 10 seconds
        setInterval(fetchDashboardData, 10000);
    };

    return eventSource;
}

// Initialize dashboard
document.addEventListener('DOMContentLoaded', () => {
    console.log('Nimbi Dashboard initializing...');

    // Initial fetch
    fetchDashboardData().then(success => {
        if (success) {
            console.log('Dashboard data loaded');
            // Setup real-time updates
            setupSSE();
        } else {
            console.log('Initial fetch failed, retrying in 5s...');
            setTimeout(fetchDashboardData, 5000);
        }
    });
});

// Export for use in other scripts
window.NimbiDashboard = {
    fetch: fetchDashboardData,
    update: updateDashboard
};
