#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

echo "===================================================================="
echo "   TINH LINH RONG ONLINE - GITHUB CODESPACES SERVER (FREE 0d)"
echo "===================================================================="

# 1. Cai cloudflared Linux neu chua co
if [ ! -x ./cloudflared ]; then
    echo "[1/3] Dang tai cloudflared Linux..."
    curl -fsSL https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -o ./cloudflared
    chmod +x ./cloudflared
fi

# 2. Khoi dong Game Server Java neu chua chay
if ! pgrep -f "tlr.server.TlrServerMain" >/dev/null 2>&1; then
    echo "[2/3] Dang khoi dong Tinh Linh Rong Java Server..."
    nohup java -Xms512M -Xmx2560M -Dfile.encoding=UTF-8 -Dtlr.serverDir=. -cp "classes:lib/*" tlr.server.TlrServerMain > server.log 2>&1 &
    for i in {1..30}; do
        if curl -fsS http://127.0.0.1:7551/api/status >/dev/null 2>&1; then
            break
        fi
        sleep 1
    done
    echo "      -> Game Server da san sang tren cong :7550/:7551/:7552!"
else
    echo "[2/3] Game Server dang chay san!"
fi

# 3. Khoi dong Cloudflare Quick Tunnel (Khong can ten mien!)
pkill -f "cloudflared tunnel" >/dev/null 2>&1 || true
rm -f tunnel.log LINK_VAO_GAME.txt
echo "[3/3] Dang tao link Online mien phi (trycloudflare.com)..."
nohup ./cloudflared tunnel --url http://127.0.0.1:7552 --no-autoupdate > tunnel.log 2>&1 &

TUNNEL_URL=""
for i in {1..25}; do
    TUNNEL_URL=$(grep -oE 'https://[-a-zA-Z0-9]+\.trycloudflare\.com' tunnel.log | head -n 1 || true)
    if [ -n "$TUNNEL_URL" ]; then
        break
    fi
    sleep 1
done

echo ""
echo "===================================================================="
if [ -n "$TUNNEL_URL" ]; then
    echo "$TUNNEL_URL" > LINK_VAO_GAME.txt
    echo "  SERVER DA ONLINE THANH CONG!"
    echo "  COPY LINK DUOI DAY DAN VAO O [SV Promax] TRONG GAME:"
    echo ""
    echo "      $TUNNEL_URL"
    echo ""
else
    echo "  Dang cho Cloudflare cap link... Xem file tunnel.log:"
    tail -n 10 tunnel.log || true
fi
echo "===================================================================="
echo "  (Xem log Server truc tiep ben duoi - Bam Ctrl+C khong lam tat Server!)"
echo ""
tail -f server.log
