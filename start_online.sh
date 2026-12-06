#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

echo "===================================================================="
echo "   TINH LINH RONG ONLINE - GITHUB CLOUD (AUTO SYNC 2 CHIEU + WEB)"
echo "===================================================================="

# 0. Cau hinh Git de dong bo du lieu nhan vat 2 chieu voi PC
git config user.name "TLR Cloud Sync" >/dev/null 2>&1 || true
git config user.email "nduyanh2562003@gmail.com" >/dev/null 2>&1 || true

echo "[0/4] Dang dong bo du lieu nhan vat moi nhat tu Cloud/PC..."
if [ -n "$(git status --porcelain data/players 2>/dev/null)" ]; then
    git add data/players
    git commit -m "Auto-save Cloud players before pull" >/dev/null 2>&1 || true
fi
git pull --rebase -X ours origin main >/dev/null 2>&1 || true

# 1. Cai cloudflared Linux neu chua co
if [ ! -x ./cloudflared ]; then
    echo "[1/4] Dang tai cloudflared Linux..."
    curl -fsSL https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -o ./cloudflared
    chmod +x ./cloudflared
fi

# 2. Khoi dong Game Server Java (khoi dong lai de nap /api/register & du lieu moi nhat)
pkill -f "tlr.server.TlrServerMain" >/dev/null 2>&1 || true
sleep 1
echo "[2/4] Dang khoi dong Tinh Linh Rong Java Server (GitHub Cloud)..."
nohup java -Xms512M -Xmx2560M -Dfile.encoding=UTF-8 -Dtlr.serverDir=. -Dtlr.serverMode="GitHub Cloud" -cp "classes:lib/*" tlr.server.TlrServerMain > server.log 2>&1 &
for i in {1..30}; do
    if curl -fsS http://127.0.0.1:7551/api/status >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
echo "      -> Game Server da san sang tren cong :7550/:7551/:7552!"

# 3. Khoi dong Cloudflare Quick Tunnel (Khong can ten mien!)
pkill -f "cloudflared tunnel" >/dev/null 2>&1 || true
rm -f tunnel.log LINK_VAO_GAME.txt
echo "[3/4] Dang tao link Online mien phi (trycloudflare.com)..."
nohup ./cloudflared tunnel --url http://127.0.0.1:7552 --no-autoupdate > tunnel.log 2>&1 &

TUNNEL_URL=""
for i in {1..25}; do
    TUNNEL_URL=$(grep -oE 'https://[-a-zA-Z0-9]+\.trycloudflare\.com' tunnel.log | head -n 1 || true)
    if [ -n "$TUNNEL_URL" ]; then
        break
    fi
    sleep 1
done

# 4. Tu dong day link moi len Trang chu https://anhsuyyy.github.io/tinh-linh-rong/
if [ -n "$TUNNEL_URL" ] && [ -n "${GITHUB_TOKEN:-}" ]; then
    echo "[4/4] Dang cap nhat tu dong link Server len Trang chu anhsuyyy.github.io..."
    HUB_DIR="/tmp/tlr-web-hub"
    rm -rf "$HUB_DIR"
    if git clone --depth 1 "https://x-access-token:${GITHUB_TOKEN}@github.com/anhsuyyy/tinh-linh-rong.git" "$HUB_DIR" >/dev/null 2>&1; then
        (
            cd "$HUB_DIR"
            git config user.name "TLR Cloud Sync"
            git config user.email "nduyanh2562003@gmail.com"
            printf "%s\n" "$TUNNEL_URL" > server.txt
            NOW_ISO=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
            cat > server.json <<EOF
{
  "url": "$TUNNEL_URL",
  "source": "GitHub Cloud",
  "updatedAt": "$NOW_ISO"
}
EOF
            if [ -n "$(git status --porcelain)" ]; then
                git add server.txt server.json
                git commit -m "Auto-point Hub to GitHub Cloud ($NOW_ISO)" >/dev/null 2>&1 || true
                if git push origin main >/dev/null 2>&1; then
                    echo "      -> Da tro Trang chu & Game ve: $TUNNEL_URL !"
                else
                    echo "      -> [Luu y] Codespace cu chua cap quyen ghi sang repo tinh-linh-rong (hay Rebuild Container 1 lan)."
                fi
            fi
        )
    fi
fi

# 5. Vong lap ngam dong bo du lieu nhan vat (data/players/*.json) moi 45 giay ve GitHub!
pkill -f "tlr_player_sync_loop" >/dev/null 2>&1 || true
nohup bash -c '
exec -a tlr_player_sync_loop bash -c '\''
while true; do
    sleep 45
    if [ -n "$(git status --porcelain data/players 2>/dev/null)" ]; then
        git add data/players
        git commit -m "Auto-sync Cloud player data $(date -u +%H:%M:%S)" >/dev/null 2>&1 || true
        git pull --rebase -X ours origin main >/dev/null 2>&1 || true
        git push origin main >/dev/null 2>&1 || true
    fi
done
'\''
' >/dev/null 2>&1 &

echo ""
echo "===================================================================="
if [ -n "$TUNNEL_URL" ]; then
    echo "$TUNNEL_URL" > LINK_VAO_GAME.txt
    echo "  TRANG CHU & DANG KY : https://anhsuyyy.github.io/tinh-linh-rong/"
    echo "  LINK SERVER ONLINE  : $TUNNEL_URL"
    echo "  DONG BO NHAN VAT    : Tu dong luu len Cloud moi 45 giay!"
else
    echo "  Dang cho Cloudflare cap link... Xem file tunnel.log:"
    tail -n 10 tunnel.log || true
fi
echo "===================================================================="
echo ""
tail -f server.log
