#!/usr/bin/env python3
"""
Nimbi Cloud Backend API
Provides system stats, SSH tunnel status, and bot activity monitoring
"""

import os
import json
import time
import subprocess
from datetime import datetime
from collections import deque
from threading import Lock

import psutil
from flask import Flask, jsonify, Response, request
from flask_cors import CORS
from dotenv import load_dotenv

load_dotenv()

app = Flask(__name__)
CORS(app, origins=["https://nimbi.cloud", "http://localhost:*"])

# In-memory storage for bot activity (newest first, max 100 entries)
bot_activity = deque(maxlen=100)
activity_lock = Lock()

# Configuration
OPENCLAW_LOG_PATH = os.getenv("OPENCLAW_LOG_PATH", "/var/log/openclaw/gateway.log")
TELEGRAM_USER_ID = os.getenv("TELEGRAM_USER_ID", "8574412167")


def get_uptime():
    """Get system uptime in human-readable format"""
    boot_time = psutil.boot_time()
    uptime_seconds = time.time() - boot_time

    days = int(uptime_seconds // 86400)
    hours = int((uptime_seconds % 86400) // 3600)
    minutes = int((uptime_seconds % 3600) // 60)

    if days > 0:
        return f"{days}d {hours}h {minutes}m"
    elif hours > 0:
        return f"{hours}h {minutes}m"
    else:
        return f"{minutes}m"


def check_ssh_tunnels():
    """Check for active SSH tunnel connections"""
    tunnels = []
    try:
        # Look for SSH processes with port forwarding
        result = subprocess.run(
            ["pgrep", "-a", "ssh"],
            capture_output=True,
            text=True,
            timeout=5
        )

        for line in result.stdout.strip().split("\n"):
            if line and ("-R" in line or "-L" in line):
                tunnels.append({
                    "pid": line.split()[0],
                    "command": " ".join(line.split()[1:])[:80],
                    "status": "active"
                })

        # Also check for autossh
        result = subprocess.run(
            ["pgrep", "-a", "autossh"],
            capture_output=True,
            text=True,
            timeout=5
        )

        for line in result.stdout.strip().split("\n"):
            if line:
                tunnels.append({
                    "pid": line.split()[0],
                    "command": " ".join(line.split()[1:])[:80],
                    "status": "active",
                    "type": "autossh"
                })

    except Exception as e:
        app.logger.error(f"Error checking SSH tunnels: {e}")

    return tunnels


def check_openclaw_status():
    """Check if OpenClaw gateway service is running"""
    try:
        result = subprocess.run(
            ["systemctl", "is-active", "openclaw-gateway"],
            capture_output=True,
            text=True,
            timeout=5
        )
        is_active = result.stdout.strip() == "active"

        # Get service uptime if active
        uptime = None
        if is_active:
            result = subprocess.run(
                ["systemctl", "show", "openclaw-gateway", "--property=ActiveEnterTimestamp"],
                capture_output=True,
                text=True,
                timeout=5
            )
            timestamp_str = result.stdout.strip().split("=")[1] if "=" in result.stdout else None
            if timestamp_str:
                uptime = timestamp_str

        return {
            "status": "online" if is_active else "offline",
            "service": "openclaw-gateway",
            "since": uptime
        }
    except Exception as e:
        app.logger.error(f"Error checking OpenClaw status: {e}")
        return {"status": "unknown", "error": str(e)}


def get_recent_logs(lines=20):
    """Get recent OpenClaw log entries"""
    logs = []
    try:
        if os.path.exists(OPENCLAW_LOG_PATH):
            result = subprocess.run(
                ["tail", "-n", str(lines), OPENCLAW_LOG_PATH],
                capture_output=True,
                text=True,
                timeout=5
            )
            logs = result.stdout.strip().split("\n") if result.stdout else []
        else:
            # Try journalctl as fallback
            result = subprocess.run(
                ["journalctl", "-u", "openclaw-gateway", "-n", str(lines), "--no-pager"],
                capture_output=True,
                text=True,
                timeout=5
            )
            logs = result.stdout.strip().split("\n") if result.stdout else []
    except Exception as e:
        app.logger.error(f"Error reading logs: {e}")

    return logs


# ============ API Routes ============

@app.route("/")
def index():
    """API health check"""
    return jsonify({
        "service": "nimbi-cloud-api",
        "status": "healthy",
        "version": "1.0.0",
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/health")
def health():
    """Health check endpoint"""
    return jsonify({"status": "ok", "timestamp": datetime.utcnow().isoformat()})


@app.route("/api/system")
def system_stats():
    """Get comprehensive system statistics"""
    cpu_percent = psutil.cpu_percent(interval=0.5)
    memory = psutil.virtual_memory()
    disk = psutil.disk_usage("/")

    # Network I/O
    net_io = psutil.net_io_counters()

    return jsonify({
        "cpu": {
            "percent": cpu_percent,
            "cores": psutil.cpu_count()
        },
        "memory": {
            "total": memory.total,
            "available": memory.available,
            "used": memory.used,
            "percent": memory.percent
        },
        "disk": {
            "total": disk.total,
            "used": disk.used,
            "free": disk.free,
            "percent": disk.percent
        },
        "network": {
            "bytes_sent": net_io.bytes_sent,
            "bytes_recv": net_io.bytes_recv
        },
        "uptime": get_uptime(),
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/vps")
def vps_status():
    """Get VPS status summary for dashboard"""
    cpu_percent = psutil.cpu_percent(interval=0.5)
    memory = psutil.virtual_memory()

    return jsonify({
        "status": "online",
        "uptime": get_uptime(),
        "cpu_percent": cpu_percent,
        "memory_percent": memory.percent,
        "ip": "76.13.116.51",
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/ssh-tunnels")
def ssh_tunnels():
    """Get SSH tunnel status"""
    tunnels = check_ssh_tunnels()
    return jsonify({
        "count": len(tunnels),
        "tunnels": tunnels,
        "status": "connected" if tunnels else "disconnected",
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/bot")
def bot_status():
    """Get Telegram bot and OpenClaw status"""
    openclaw = check_openclaw_status()

    with activity_lock:
        recent_activity = list(bot_activity)[:10]
        commands_today = sum(
            1 for a in bot_activity
            if a.get("date") == datetime.utcnow().strftime("%Y-%m-%d")
        )

    return jsonify({
        "name": "@nimbicloudbot",
        "platform": "Telegram",
        "openclaw": openclaw,
        "commands_today": commands_today,
        "recent_activity": recent_activity,
        "user_id": TELEGRAM_USER_ID,
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/activity")
def get_activity():
    """Get bot activity history"""
    limit = request.args.get("limit", 50, type=int)

    with activity_lock:
        activities = list(bot_activity)[:limit]

    return jsonify({
        "count": len(activities),
        "activities": activities,
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/activity", methods=["POST"])
def log_activity():
    """
    Webhook to log bot activity
    Can be called by OpenClaw or external services
    """
    data = request.get_json() or {}

    activity = {
        "id": int(time.time() * 1000),
        "type": data.get("type", "command"),
        "user": data.get("user", "unknown"),
        "user_id": data.get("user_id"),
        "command": data.get("command", data.get("message", "")),
        "response_length": data.get("response_length"),
        "timestamp": datetime.utcnow().isoformat(),
        "date": datetime.utcnow().strftime("%Y-%m-%d")
    }

    with activity_lock:
        bot_activity.appendleft(activity)

    return jsonify({"status": "logged", "activity": activity})


@app.route("/api/logs")
def logs():
    """Get recent OpenClaw logs"""
    lines = request.args.get("lines", 20, type=int)
    log_entries = get_recent_logs(lines)

    return jsonify({
        "count": len(log_entries),
        "logs": log_entries,
        "source": OPENCLAW_LOG_PATH,
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/dashboard")
def dashboard_data():
    """Get all dashboard data in one call"""
    cpu_percent = psutil.cpu_percent(interval=0.5)
    memory = psutil.virtual_memory()
    disk = psutil.disk_usage("/")

    openclaw = check_openclaw_status()
    tunnels = check_ssh_tunnels()

    with activity_lock:
        recent_activity = list(bot_activity)[:5]
        commands_today = sum(
            1 for a in bot_activity
            if a.get("date") == datetime.utcnow().strftime("%Y-%m-%d")
        )

    return jsonify({
        "bot": {
            "name": "@nimbicloudbot",
            "status": openclaw["status"],
            "platform": "Telegram",
            "commands_today": commands_today
        },
        "vps": {
            "status": "online",
            "uptime": get_uptime(),
            "ip": "76.13.116.51"
        },
        "system": {
            "cpu_percent": cpu_percent,
            "memory_percent": memory.percent,
            "disk_percent": disk.percent
        },
        "ssh_tunnels": {
            "count": len(tunnels),
            "status": "connected" if tunnels else "disconnected"
        },
        "recent_activity": recent_activity,
        "timestamp": datetime.utcnow().isoformat()
    })


@app.route("/api/stream")
def stream():
    """Server-Sent Events stream for real-time updates"""
    def generate():
        while True:
            # Send dashboard data every 5 seconds
            cpu_percent = psutil.cpu_percent(interval=0.5)
            memory = psutil.virtual_memory()

            openclaw = check_openclaw_status()
            tunnels = check_ssh_tunnels()

            with activity_lock:
                commands_today = sum(
                    1 for a in bot_activity
                    if a.get("date") == datetime.utcnow().strftime("%Y-%m-%d")
                )

            data = {
                "bot_status": openclaw["status"],
                "commands_today": commands_today,
                "cpu_percent": cpu_percent,
                "memory_percent": memory.percent,
                "ssh_tunnels": len(tunnels),
                "uptime": get_uptime(),
                "timestamp": datetime.utcnow().isoformat()
            }

            yield f"data: {json.dumps(data)}\n\n"
            time.sleep(5)

    return Response(
        generate(),
        mimetype="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "Access-Control-Allow-Origin": "*"
        }
    )


if __name__ == "__main__":
    port = int(os.getenv("PORT", 5000))
    debug = os.getenv("FLASK_DEBUG", "false").lower() == "true"
    app.run(host="0.0.0.0", port=port, debug=debug)
