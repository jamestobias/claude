# Nimbi Cloud Dashboard Backend

Backend API for the Nimbi Cloud dashboard - monitors your OpenClaw Telegram bot, VPS stats, and SSH tunnels.

## Features

- **Bot Monitoring**: Track @nimbicloudbot activity and commands
- **System Stats**: CPU, memory, disk usage in real-time
- **SSH Tunnel Status**: Monitor active tunnel connections
- **Real-time Updates**: Server-Sent Events for live dashboard updates
- **Activity Logging**: Webhook endpoint to log bot commands

## Quick Start

### On your VPS (76.13.116.51):

```bash
# Clone and deploy
git clone <repo-url> /opt/nimbi-api
cd /opt/nimbi-api
chmod +x deploy.sh
sudo ./deploy.sh
```

### Configure Nginx

Add to your `/etc/nginx/sites-available/nimbi.cloud`:

```nginx
location /api {
    proxy_pass http://127.0.0.1:5000;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;

    # SSE support
    proxy_set_header Connection '';
    proxy_buffering off;
    proxy_cache off;
}
```

Then reload nginx:
```bash
sudo nginx -t && sudo systemctl reload nginx
```

### Update Dashboard

Replace `/var/www/nimbi.cloud/index.html` with the new `index.html` and copy `dashboard.js`:

```bash
cp index.html /var/www/nimbi.cloud/
cp dashboard.js /var/www/nimbi.cloud/
```

## API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/health` | GET | Health check |
| `/api/dashboard` | GET | All dashboard data in one call |
| `/api/system` | GET | Detailed system stats |
| `/api/vps` | GET | VPS status summary |
| `/api/bot` | GET | Bot and OpenClaw status |
| `/api/ssh-tunnels` | GET | SSH tunnel status |
| `/api/activity` | GET | Bot activity history |
| `/api/activity` | POST | Log new activity (webhook) |
| `/api/logs` | GET | Recent OpenClaw logs |
| `/api/stream` | GET | SSE real-time updates |

## Logging Bot Activity

To log bot commands, POST to `/api/activity`:

```bash
curl -X POST https://nimbi.cloud/api/activity \
  -H "Content-Type: application/json" \
  -d '{
    "type": "command",
    "user": "James",
    "user_id": "8574412167",
    "command": "/start",
    "response_length": 150
  }'
```

## Configuration

Copy `.env.example` to `.env` and adjust:

```bash
PORT=5000
OPENCLAW_LOG_PATH=/var/log/openclaw/gateway.log
TELEGRAM_USER_ID=8574412167
```

## Service Management

```bash
# Status
sudo systemctl status nimbi-api

# Restart
sudo systemctl restart nimbi-api

# Logs
sudo journalctl -u nimbi-api -f
```
