#!/bin/bash
# Nimbi Cloud API Deployment Script
# Run as root on the VPS

set -e

INSTALL_DIR="/opt/nimbi-api"
SERVICE_NAME="nimbi-api"

echo "=== Nimbi Cloud API Deployment ==="
echo ""

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo "Please run as root"
    exit 1
fi

# Install system dependencies
echo "[1/6] Installing system dependencies..."
apt-get update -qq
apt-get install -y -qq python3 python3-pip python3-venv

# Create installation directory
echo "[2/6] Setting up installation directory..."
mkdir -p "$INSTALL_DIR"
cp -r . "$INSTALL_DIR/"
cd "$INSTALL_DIR"

# Create virtual environment
echo "[3/6] Creating Python virtual environment..."
python3 -m venv venv
source venv/bin/activate

# Install Python dependencies
echo "[4/6] Installing Python dependencies..."
pip install --quiet --upgrade pip
pip install --quiet -r requirements.txt

# Create .env file if not exists
if [ ! -f .env ]; then
    echo "[*] Creating .env from example..."
    cp .env.example .env
fi

# Install systemd service
echo "[5/6] Installing systemd service..."
cp nimbi-api.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable "$SERVICE_NAME"
systemctl restart "$SERVICE_NAME"

# Configure nginx (if installed)
echo "[6/6] Checking nginx configuration..."
if command -v nginx &> /dev/null; then
    if [ ! -f /etc/nginx/sites-available/nimbi-api ]; then
        cat > /etc/nginx/sites-available/nimbi-api << 'NGINX'
# Nimbi API reverse proxy
# Add this to your existing nimbi.cloud server block or include it

location /api {
    proxy_pass http://127.0.0.1:5000;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;

    # SSE support
    proxy_set_header Connection '';
    proxy_buffering off;
    proxy_cache off;
    chunked_transfer_encoding off;
}
NGINX
        echo "[*] Created nginx config at /etc/nginx/sites-available/nimbi-api"
        echo "[!] Add the location block to your nimbi.cloud nginx config"
    fi
fi

# Verify service is running
sleep 2
if systemctl is-active --quiet "$SERVICE_NAME"; then
    echo ""
    echo "=== Deployment Complete ==="
    echo "API running at: http://127.0.0.1:5000"
    echo "Service status: systemctl status $SERVICE_NAME"
    echo ""
    echo "Test the API:"
    echo "  curl http://localhost:5000/api/health"
    echo "  curl http://localhost:5000/api/dashboard"
    echo ""
    echo "Next steps:"
    echo "1. Update your nginx config to proxy /api to the API service"
    echo "2. Update your dashboard JavaScript to fetch from /api/dashboard"
else
    echo ""
    echo "[ERROR] Service failed to start"
    echo "Check logs: journalctl -u $SERVICE_NAME -n 50"
    exit 1
fi
