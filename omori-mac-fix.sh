#!/bin/bash

set -euo pipefail

readonly VERSION="2.0.0"
readonly STEAM_OMORI_PATH="$HOME/Library/Application Support/Steam/steamapps/common/OMORI"
readonly BACKUP_SUFFIX=".backup-original"
readonly NWJS_VERSION="0.77.0"
readonly NWJS_URL="https://dl.nwjs.io/v${NWJS_VERSION}/nwjs-v${NWJS_VERSION}-osx-arm64.zip"
readonly POLYFILL_URL="https://github.com/SnowpMakes/omori-apple-silicon/releases/download/v1.1.0/node-polyfill-patch.js"
readonly GREENWORKS_JS_URL="https://github.com/SnowpMakes/omori-apple-silicon/releases/download/v1.1.0/greenworks.js"
readonly GREENWORKS_NODE_URL="https://github.com/SnowpMakes/greenworks-arm64/releases/download/v1.0.0/greenworks-osxarm64.node"
readonly STEAMWORKS_URL="https://dl.snowp.io/omori-apple-silicon/steam.zip"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

banner() {
    echo ""
    echo -e "${CYAN}${BOLD}╔═══════════════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}${BOLD}║       OMORI - Patch Mac Apple Silicon v${VERSION}     ║${NC}"
    echo -e "${CYAN}${BOLD}║                                                       ║${NC}"
    echo -e "${CYAN}${BOLD}╚═══════════════════════════════════════════════════════╝${NC}"
    echo ""
}

log_info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn()    { echo -e "${YELLOW}[ATTENTION]${NC} $1"; }
log_error()   { echo -e "${RED}[ERREUR]${NC} $1"; }
log_step()    { echo -e "${BOLD}${CYAN}>>> $1${NC}"; }

check_architecture() {
    local arch
    arch=$(uname -m)
    if [[ "$arch" != "arm64" ]]; then
        log_error "This script is designed for Apple Silicon Macs (arm64)."
        log_error "Detected architecture : $arch"
        log_error "If you are on an Intel Mac, this patch is not necessary — OMORI should run natively."
        exit 1
    fi
    log_success "Apple Silicon (arm64) architecture detected."
}

check_omori_installed() {
    if [[ ! -d "$STEAM_OMORI_PATH" ]] || [[ ! -d "$STEAM_OMORI_PATH/OMORI.app" ]]; then
        log_error "OMORI not found in the Steam folder."
        log_error "Expected path : $STEAM_OMORI_PATH"
        echo ""
        log_info "Make sure that :"
        log_info "  1. Steam is installed"
        log_info "  2. OMORI is downloaded via Steam"
        log_info "  3. You have launched the game at least once (even if it crashes)"
        exit 1
    fi
    log_success "OMORI found in : $STEAM_OMORI_PATH"
}

check_dependencies() {
    local missing=0
    for cmd in curl unzip cp mv rm mktemp; do
        if ! command -v "$cmd" &>/dev/null; then
            log_error "Required command missing ; $cmd"
            missing=1
        fi
    done
    if [[ $missing -eq 1 ]]; then
        log_error "Install the missing dependencies before continuing."
        exit 1
    fi
    log_success "All system dependencies are present."
}

get_omori_status() {
    log_step "Current OMORI status"
    echo ""

    if [[ ! -d "$STEAM_OMORI_PATH/OMORI.app" ]]; then
        log_error "OMORI.app not found."
        return
    fi

    local app_binary="$STEAM_OMORI_PATH/OMORI.app/Contents/MacOS/nwjs"
    if [[ -f "$app_binary" ]]; then
        local binary_arch
        binary_arch=$(file "$app_binary" 2>/dev/null || echo "inconnu")
        if echo "$binary_arch" | grep -q "arm64"; then
            log_success "Binaire nw.js : arm64 (patché)"
        elif echo "$binary_arch" | grep -q "x86_64"; then
            log_warn "Binaire nw.js : x86_64 (original, non patché)"
        else
            log_info "Binaire nw.js : $binary_arch"
        fi
    fi

    local libs_dir="$STEAM_OMORI_PATH/OMORI.app/Contents/Resources/app.nw/js/libs"
    if [[ -f "$libs_dir/greenworks-osxarm64.node" ]]; then
        log_success "Greenworks arm64 : installé"
    else
        log_warn "Greenworks arm64 : absent"
    fi

    if [[ -f "$libs_dir/node-polyfill-patch.js" ]]; then
        log_success "Polyfill Node.js (fix sauvegarde) : installé"
    else
        log_warn "Polyfill Node.js (fix sauvegarde) : absent"
    fi

    if [[ -d "$STEAM_OMORI_PATH/OMORI${BACKUP_SUFFIX}.app" ]]; then
        log_success "Sauvegarde originale : présente"
    else
        log_info "Sauvegarde originale : absente"
    fi

    local nwjs_profile_dir="$HOME/Library/Application Support/nwjs"
    if [[ -d "$nwjs_profile_dir" ]]; then
        log_info "Profil NW.js : présent dans ~/Library/Application Support/nwjs"
    else
        log_info "Profil NW.js : propre (absent)"
    fi

    echo ""
}

create_backup() {
    log_step "Création de la sauvegarde..."

    local backup_path="$STEAM_OMORI_PATH/OMORI${BACKUP_SUFFIX}.app"

    if [[ -d "$backup_path" ]]; then
        log_info "Une sauvegarde existe déjà. Remplacement..."
        rm -rf "$backup_path"
    fi

    cp -R "$STEAM_OMORI_PATH/OMORI.app" "$backup_path"
    log_success "Sauvegarde créée : OMORI${BACKUP_SUFFIX}.app"
}

download_with_retry() {
    local url="$1"
    local output="$2"
    local description="$3"
    local max_retries=3
    local attempt=1

    while [[ $attempt -le $max_retries ]]; do
        log_info "Download $description (Attempt $attempt/$max_retries)..."
        if curl -#L -o "$output" "$url" 2>&1; then
            if [[ -f "$output" ]] && [[ -s "$output" ]]; then
                log_success "$description downloaded."
                return 0
            fi
        fi
        log_warn "Failed to download $description, retrying..."
        attempt=$((attempt + 1))
        sleep 2
    done

    log_error "Failed to download $description after $max_retries attempts."
    return 1
}

apply_patch() {
    log_step "Applying the Apple Silicon patch..."
    echo ""

    check_architecture
    check_omori_installed
    check_dependencies

    echo ""
    create_backup

    local tmpdir
    tmpdir=$(mktemp -d /tmp/omori-fix.XXXXXX) || {
        log_error "Unable to create a temporary folder."
        exit 1
    }
    trap "rm -rf '$tmpdir'" EXIT

    log_info "Temporary file : $tmpdir"
    cd "$tmpdir"

    echo ""
    log_step "Downloading components..."

    download_with_retry "$NWJS_URL" "nwjs.zip" "NW.js v${NWJS_VERSION} arm64"
    download_with_retry "$POLYFILL_URL" "node-polyfill-patch.js" "Polyfill Node.js (fix sauvegarde)"
    download_with_retry "$GREENWORKS_JS_URL" "greenworks.js" "Greenworks JS"
    download_with_retry "$GREENWORKS_NODE_URL" "greenworks-osxarm64.node" "Greenworks arm64 natif"
    download_with_retry "$STEAMWORKS_URL" "steam.zip" "Steamworks 1.53a"

    echo ""
    log_step "Extracting archives..."

    unzip -q nwjs.zip
    log_success "NW.js extracted."
    unzip -qq steam.zip
    log_success "Steamworks extracted."

    echo ""
    log_step "Assembling the patched game..."

    mv "$STEAM_OMORI_PATH/OMORI.app" "./OMORI.original.app"

    mv "./nwjs-v${NWJS_VERSION}-osx-arm64/nwjs.app" "./OMORI.app"

    mv -f "./OMORI.original.app/Contents/Resources/app.nw" "./OMORI.app/Contents/Resources/"
    mv -f "./OMORI.original.app/Contents/Resources/app.icns" "./OMORI.app/Contents/Resources/"

    local libs_dest="./OMORI.app/Contents/Resources/app.nw/js/libs"
    mv -f "./node-polyfill-patch.js" "$libs_dest/"
    mv -f "./greenworks.js" "$libs_dest/"
    mv -f "./greenworks-osxarm64.node" "$libs_dest/"
    mv -f ./steam/libsteam_api.dylib "$libs_dest/"
    mv -f ./steam/libsdkencryptedappticket.dylib "$libs_dest/"

    log_success "Components assembled."

    echo ""
    log_step "Applying additional corrections..."

    fix_fullscreen_internal "./OMORI.app"
    clean_nwjs_profiles_silent

    echo ""
    log_step "Moving the patched game to Steam..."

    mv "./OMORI.app" "$STEAM_OMORI_PATH/OMORI.app"
    rm -rf "./OMORI.original.app"

    log_success "Patched game installed successfully!"
    echo ""
    echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}${BOLD}  PATCH APPLIED SUCCESSFULLY !${NC}"
    echo -e "${GREEN}${BOLD}═══════════════════════════════════════════════════${NC}"
    echo ""
    echo -e "  ${BOLD}Launch OMORI via Steam to play.${NC}"
    echo ""
    echo -e "  ${YELLOW}Notes :${NC}"
    echo -e "  - If Steam updates OMORI, re-run this script."
    echo -e "  - Use ${CYAN}--restore${NC} to revert to the original version."
    echo -e "  - Use ${CYAN}--clean-profiles${NC} if the profile error reappears."
    echo ""
}

fix_fullscreen_internal() {
    local app_path="$1"
    local package_json="$app_path/Contents/Resources/app.nw/package.json"

    if [[ ! -f "$package_json" ]]; then
        log_warn "package.json Not found, full-screen correction ignored."
        return
    fi

    if ! command -v python3 &>/dev/null; then
        log_warn "Python3 not found — package.json correction ignored."
        return
    fi

    python3 -c "
import json
p = '''$package_json'''
try:
    with open(p) as f:
        d = json.load(f)
    w = d.setdefault('window', {})
    changed = False
    for k, v in [('width',816),('height',624),('resizable',True),('fullscreen',False),('title','OMORI')]:
        if w.get(k) != v:
            w[k] = v
            changed = True
    if changed:
        with open(p, 'w') as f:
            json.dump(d, f, indent=2)
except Exception:
    pass
"
    log_success "Optimized window/full screen configuration."
}

fix_fullscreen_standalone() {
    log_step "Full screen correction..."

    check_omori_installed

    local package_json="$STEAM_OMORI_PATH/OMORI.app/Contents/Resources/app.nw/package.json"

    if [[ ! -f "$package_json" ]]; then
        log_error "package.json not found in OMORI.app."
        exit 1
    fi

    fix_fullscreen_internal "$STEAM_OMORI_PATH/OMORI.app"

    echo ""
    log_info "Full screen tip :"
    log_info "  - Use ${BOLD}Cmd+F${NC} or ${BOLD}Alt+Enter${NC} in-game to toggle."
    log_info "  - If the full screen flickers, stay in windowed mode"
    log_info "    and manually resize the window (it is now resizable)."
    echo ""
}

clean_nwjs_profiles_silent() {
    local profiles_cleaned=0
    for dir in \
        "$HOME/Library/Application Support/nwjs" \
        "$HOME/Library/Application Support/nw-demo" \
        "$HOME/Library/Caches/nwjs" \
        "$HOME/Library/Caches/nw-demo"; do
        if [[ -d "$dir" ]]; then
            rm -rf "$dir"
            profiles_cleaned=1
        fi
    done
    if [[ $profiles_cleaned -eq 1 ]]; then
        log_success "NW.js profiles cleaned (preventing profile error)."
    fi
}

clean_nwjs_profiles() {
    log_step "Profile cleaning NW.js..."
    echo ""

    local found=0
    for dir in \
        "$HOME/Library/Application Support/nwjs" \
        "$HOME/Library/Application Support/nw-demo" \
        "$HOME/Library/Caches/nwjs" \
        "$HOME/Library/Caches/nw-demo"; do
        if [[ -d "$dir" ]]; then
            log_info "Suppression de : $dir"
            rm -rf "$dir"
            found=1
        fi
    done

    if [[ $found -eq 0 ]]; then
        log_info "No NW.js profiles to clean. Everything is clean."
    else
        log_success "NW.js profiles deleted."
        log_info "The profiles will be recreated automatically on the next OMORI launch."
    fi
    echo ""
}

restore_backup() {
    log_step "Restoration of the original version of OMORI..."
    echo ""

    check_omori_installed

    local backup_path="$STEAM_OMORI_PATH/OMORI${BACKUP_SUFFIX}.app"

    if [[ ! -d "$backup_path" ]]; then
        log_error "No backup found."
        log_info "Expected path : $backup_path"
        log_info "You can also verify the integrity of the files via Steam:"
        log_info "  Steam > OMORI > Properties > Local Files > Verify Integrity"
        exit 1
    fi

    rm -rf "$STEAM_OMORI_PATH/OMORI.app"
    mv "$backup_path" "$STEAM_OMORI_PATH/OMORI.app"

    clean_nwjs_profiles_silent

    log_success "OMORI restored to its original version."
    log_info "The backup was used and deleted."
    echo ""
}

usage() {
    echo -e "${BOLD}Usage :${NC}"
    echo -e "  $0 ${CYAN}--patch${NC}            Apply the full patch (recommended)"
    echo -e "  $0 ${CYAN}--restore${NC}          Restore the original version from the backup"
    echo -e "  $0 ${CYAN}--clean-profiles${NC}   Cleans NW.js profiles (fixes profile error)"
    echo -e "  $0 ${CYAN}--fix-fullscreen${NC}   Fixes full-screen configuration"
    echo -e "  $0 ${CYAN}--status${NC}           Displays the current status of OMORI"
    echo -e "  $0 ${CYAN}--help${NC}             Displays this help"
    echo ""
    echo -e "${BOLD}Problèmes corrigés :${NC}"
    echo -e "  ${GREEN}✓${NC} Crash on startup / black screen on Apple Silicon"
    echo -e "  ${GREEN}✓${NC} TypeError when saving (fs.writeFile deprecated)"
    echo -e "  ${GREEN}✓${NC} Error 'NW.js profile incompatible'"
    echo -e "  ${GREEN}✓${NC} Full-screen issue (window is now resizable as an alternative)"
    echo ""
    echo -e "${BOLD}Recommended order :${NC}"
    echo -e "  1. Install OMORI via Steam and launch it once (it will crash, this is normal)"
    echo -e "  2. Run : ${CYAN}./omori-mac-fix.sh --patch${NC}"
    echo -e "  3. Launch OMORI via Steam — enjoy the game ;) !"
    echo ""
}

main() {
    banner

    if [[ $# -eq 0 ]]; then
        usage
        exit 0
    fi

    case "$1" in
        --patch)
            apply_patch
            ;;
        --restore)
            restore_backup
            ;;
        --clean-profiles)
            clean_nwjs_profiles
            ;;
        --fix-fullscreen)
            fix_fullscreen_standalone
            ;;
        --status)
            check_omori_installed
            get_omori_status
            ;;
        --help|-h)
            usage
            ;;
        *)
            log_error "Option inconnue : $1"
            echo ""
            usage
            exit 1
            ;;
    esac
}

main "$@"
