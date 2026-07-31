#!/bin/bash

# ══════════════════════════════════════════════════════════════════════════════
#  mkv-tool.sh: Interactive MKV track extractor & combiner
#  Usage: bash mkv-tool.sh [optional/path/to/folder]
# ══════════════════════════════════════════════════════════════════════════════

# ── Distro & package manager detection ───────────────────────────────────────

detect_pm() {
    local distro_id id_like
    if [ -f /etc/os-release ]; then
        distro_id=$(grep '^ID='      /etc/os-release | cut -d= -f2 | tr -d '"' | tr '[:upper:]' '[:lower:]')
        id_like=$(  grep '^ID_LIKE=' /etc/os-release | cut -d= -f2 | tr -d '"' | tr '[:upper:]' '[:lower:]')
        case "$distro_id" in
            debian|ubuntu|linuxmint|pop|kali|raspbian|elementary|zorin|neon)
                echo "apt"; return ;;
            fedora|rhel|centos|rocky|almalinux|ol|nobara|amzn)
                command -v dnf &>/dev/null && echo "dnf" || echo "yum"; return ;;
            arch|manjaro|endeavouros|garuda|cachyos|artix)
                echo "pacman"; return ;;
            alpine)
                echo "apk"; return ;;
            opensuse*|sles)
                echo "zypper"; return ;;
        esac
        case "$id_like" in
            *debian*|*ubuntu*) echo "apt";    return ;;
            *fedora*|*rhel*|*centos*)
                command -v dnf &>/dev/null && echo "dnf" || echo "yum"; return ;;
            *arch*)            echo "pacman"; return ;;
            *suse*)            echo "zypper"; return ;;
        esac
    fi
    for pm in apt dnf yum pacman apk zypper; do
        command -v "$pm" &>/dev/null && echo "$pm" && return
    done
    echo "unknown"
}

pkg_for() {
    local tool="$1" pm="$2"
    case "$tool" in
        mkvmerge|mkvextract)
            case "$pm" in pacman) echo "mkvtoolnix-cli" ;; *) echo "mkvtoolnix" ;; esac ;;
        whiptail)
            case "$pm" in
                apt)     echo "whiptail" ;;
                dnf|yum) echo "newt"     ;;
                pacman)  echo "libnewt"  ;;
                apk)     echo "newt"     ;;
                zypper)  echo "newt"     ;;
                *)       echo "whiptail" ;;
            esac ;;
    esac
}

build_install_cmd() {
    local pm="$1"; shift; local pkgs=("$@")
    local s=""; [ "$(id -u)" -ne 0 ] && s="sudo "
    case "$pm" in
        apt)    echo "${s}apt-get install -y ${pkgs[*]}" ;;
        dnf)    echo "${s}dnf install -y ${pkgs[*]}"     ;;
        yum)    echo "${s}yum install -y ${pkgs[*]}"     ;;
        pacman) echo "${s}pacman -S --noconfirm ${pkgs[*]}" ;;
        apk)    echo "${s}apk add ${pkgs[*]}"            ;;
        zypper) echo "${s}zypper install -y ${pkgs[*]}"  ;;
    esac
}

# ── Dependency check ──────────────────────────────────────────────────────────

PM=$(detect_pm)
DISTRO_LABEL="Unknown"
[ -f /etc/os-release ] && \
    DISTRO_LABEL=$(grep '^PRETTY_NAME=' /etc/os-release | cut -d= -f2 | tr -d '"')

declare -a missing_tools=() missing_pkgs=()
for tool in mkvmerge mkvextract whiptail; do
    if ! command -v "$tool" &>/dev/null; then
        missing_tools+=("$tool")
        pkg=$(pkg_for "$tool" "$PM")
        if [ -n "$pkg" ] && [[ ! " ${missing_pkgs[*]} " =~ " ${pkg} " ]]; then
            missing_pkgs+=("$pkg")
        fi
    fi
done

if [ ${#missing_tools[@]} -gt 0 ]; then
    echo ""
    echo "  ┌─────────────────────────────────────────────────────────┐"
    echo "  │  mkv-tool: Missing Dependencies                         │"
    echo "  └─────────────────────────────────────────────────────────┘"
    echo ""
    echo "  System  : $DISTRO_LABEL"
    echo "  Pkg mgr : ${PM:-not detected}"
    echo ""
    echo "  Missing tools:"
    for t in "${missing_tools[@]}"; do echo "    ✗  $t"; done
    echo ""
    if [ "$PM" = "unknown" ] || [ ${#missing_pkgs[@]} -eq 0 ]; then
        echo "  Could not detect a supported package manager."
        echo "  Please install the missing tools manually and re-run."
        echo ""; exit 1
    fi
    INSTALL_CMD=$(build_install_cmd "$PM" "${missing_pkgs[@]}")
    echo "  Install command:"; echo ""; echo "    $INSTALL_CMD"; echo ""
    echo "  ─────────────────────────────────────────────────────────"
    printf "  Run this now and restart automatically? [y/N] "
    read -r answer </dev/tty; echo ""
    if [[ "$answer" =~ ^[Yy]$ ]]; then
        echo "  ▶  Running: $INSTALL_CMD"; echo ""
        eval "$INSTALL_CMD"; install_rc=$?; echo ""
        if [ $install_rc -ne 0 ]; then
            echo "  ✗  Install failed (exit $install_rc). Please run manually."; echo ""; exit 1
        fi
        echo "  ✓  Install complete, restarting mkv-tool..."; echo ""
        sleep 1; exec bash "$0" "$@"
    else
        echo "  Run the install command above, then re-run this script."; echo ""; exit 1
    fi
fi

# ── Shared globals ────────────────────────────────────────────────────────────

TITLE="MKV Tool"
term_h=$(tput lines 2>/dev/null || echo 24)
term_w=$(tput cols  2>/dev/null || echo 80)
box_w=$(( term_w < 76 ? term_w - 2 : 76 ))

wt_msg()   { whiptail --title "$TITLE" --msgbox  "$1" "${2:-10}" "${3:-$box_w}"; }
wt_yesno() { whiptail --title "$TITLE" --yesno   "$1" "${2:-9}"  "${3:-$box_w}"; }
hr()       { printf '%.0s─' $(seq 1 "${1:-60}"); echo; }
pause()    { echo ""; echo "Press ENTER to continue..."; read -r </dev/tty; }

# ── Permission helpers ────────────────────────────────────────────────────────

TMPWORK=""   # set to temp path when a /tmp fallback is used

# Try to create a directory; fall back to /tmp on failure.
# Prints the actual path to use on stdout. Returns 1 if even /tmp fails.
safe_mkdir() {
    local target="$1"
    if mkdir -p "$target" 2>/dev/null && [ -w "$target" ]; then
        echo "$target"; return 0
    fi
    local tmp="/tmp/mkv-tool-$$-$(basename "$target")"
    if mkdir -p "$tmp" 2>/dev/null && [ -w "$tmp" ]; then
        TMPWORK="$tmp"
        echo "$tmp"; return 0
    fi
    return 1
}

# Move src to dst; fall back to cp+rm for cross-device (tmpfs → ext4 etc.)
smart_move() {
    local src="$1" dst="$2"
    mv "$src" "$dst" 2>/dev/null && return 0
    # Cross-device fallback
    cp -r "$src" "$dst" 2>/dev/null && rm -rf "$src" 2>/dev/null && return 0
    return 1
}

# Loop asking the user where to move a temp directory until they succeed or give up.
offer_move() {
    local src="$1"        # the temp dir holding output
    local suggested="$2"  # default destination to pre-fill

    wt_msg "Output was written to a temporary location:\n\n  $src\n\n⚠  These files will be lost on reboot.\nYou will now be asked where to move them." 13

    while true; do
        local dest
        dest=$(
            whiptail --title "$TITLE: Move Output Files" \
                --inputbox \
                "Temp location:\n  $src\n\nEnter destination (leave blank to skip and keep in /tmp):" \
                13 "$box_w" "$suggested" \
                3>&1 1>&2 2>&3
        ) || break   # user hit Cancel → leave in /tmp

        # Skip / leave in tmp
        [ -z "$dest" ] && break

        # Expand tilde
        dest="${dest/#\~/$HOME}"

        # Create destination if it doesn't exist
        if [ ! -d "$dest" ]; then
            if wt_yesno "Directory does not exist:\n  $dest\n\nCreate it?"; then
                if ! mkdir -p "$dest" 2>/dev/null; then
                    wt_msg "Could not create directory:\n  $dest\n\nCheck permissions and try a different path." 11
                    continue
                fi
            else
                continue
            fi
        fi

        # Write permission check
        if [ ! -w "$dest" ]; then
            wt_msg "No write permission to:\n  $dest\n\nTry a different path." 10
            continue
        fi

        # Attempt move
        if smart_move "$src" "$dest"; then
            TMPWORK=""
            wt_msg "✓  Files moved to:\n  $dest" 9
            return 0
        else
            wt_msg "Move failed to:\n  $dest\n\nThis can happen across different filesystems.\nTry a different path or check disk space." 12
        fi
    done

    # User gave up, make sure they know where the files are
    if [ -d "$src" ] && [ "$(ls -A "$src" 2>/dev/null)" ]; then
        wt_msg "Files remain in temporary storage:\n\n  $src\n\n⚠  Retrieve them before rebooting.\n   They will be lost when the system restarts." 14
    fi
}

# ── Working directory ─────────────────────────────────────────────────────────

if [ -n "${1:-}" ]; then
    if [ ! -d "$1" ]; then
        echo "ERROR: Not a valid directory: $1"
        exit 1
    fi
    WORKDIR="$(realpath "$1")"
else
    raw_input=$(
        whiptail --title "$TITLE: Working Directory" \
            --inputbox "Enter the folder to work in:\n(press ENTER to use current directory)" \
            11 "$box_w" "$(pwd)" \
            3>&1 1>&2 2>&3
    ) || { echo "Cancelled."; exit 0; }

    raw_input="${raw_input/#\~/$HOME}"

    if [ -z "$raw_input" ]; then
        WORKDIR="$(pwd)"
    elif [ ! -d "$raw_input" ]; then
        if wt_yesno "Directory does not exist:\n  $raw_input\n\nCreate it?" 10; then
            mkdir -p "$raw_input" || { echo "ERROR: Could not create directory."; exit 1; }
            WORKDIR="$(realpath "$raw_input")"
        else
            echo "Cancelled."; exit 0
        fi
    else
        WORKDIR="$(realpath "$raw_input")"
    fi
fi

# Warn early if the working directory itself isn't writable, don't abort,
# safe_mkdir will handle the fallback per-operation.
if [ ! -w "$WORKDIR" ]; then
    wt_msg "⚠  Warning: no write permission to:\n  $WORKDIR\n\nOperations that need to write files will use\na temporary location in /tmp instead.\nYou will be offered to move outputs afterwards." 13
fi

echo ""
echo "  Working directory: $WORKDIR"
echo ""
sleep 0.6

# ══════════════════════════════════════════════════════════════════════════════
#  MAIN MENU
# ══════════════════════════════════════════════════════════════════════════════

main_choice=$(
    whiptail --title "$TITLE" \
        --menu "What would you like to do?" \
        14 "$box_w" 3 \
        "1" "Extract   : Split an MKV into individual track files" \
        "2" "Combine   : Build a new MKV from already-extracted tracks" \
        "3" "Both      : Extract then immediately combine" \
        3>&1 1>&2 2>&3
) || { echo "Cancelled."; exit 0; }

# ══════════════════════════════════════════════════════════════════════════════
#  EXTRACT FLOW
# ══════════════════════════════════════════════════════════════════════════════

do_extract() {
    # ── Pick source MKV ───────────────────────────────────────────────────────

    mapfile -t all_files < <(
        find "$WORKDIR" -maxdepth 1 -type f -iname "*.mkv" | sort
    )

    if [ ${#all_files[@]} -eq 0 ]; then
        wt_msg "No MKV files found in:\n  $WORKDIR"
        return 1
    fi
    if [ ${#all_files[@]} -gt 25 ]; then
        wt_msg "Too many MKV files (${#all_files[@]}) in this directory.\n\nPlease use a folder with 25 or fewer MKV files." 10
        return 1
    fi

    local menu_items=() i=1
    for f in "${all_files[@]}"; do
        menu_items+=("$i" "$(basename "$f")")
        (( i++ ))
    done

    local list_h=$(( ${#all_files[@]} < (term_h - 10) ? ${#all_files[@]} : (term_h - 10) ))
    [ "$list_h" -lt 3 ] && list_h=3

    local choice
    choice=$(
        whiptail --title "$TITLE: Select File to Extract" \
            --menu "Select the MKV to extract tracks from:" \
            $(( list_h + 8 )) "$box_w" "$list_h" \
            "${menu_items[@]}" \
            3>&1 1>&2 2>&3
    ) || return 1

    EXTRACT_SOURCE="${all_files[$((choice - 1))]}"
    EXTRACT_BASE="$(basename "$EXTRACT_SOURCE")"
    EXTRACT_STEM="${EXTRACT_BASE%.*}"

    # ── Pre-flight checks ─────────────────────────────────────────────────────

    if [ ! -r "$EXTRACT_SOURCE" ]; then
        wt_msg "Cannot read source file:\n  $EXTRACT_BASE\n\nCheck file permissions." 10
        return 1
    fi

    local ideal_outdir="$WORKDIR/${EXTRACT_STEM}_tracks"
    local actual_outdir
    actual_outdir=$(safe_mkdir "$ideal_outdir")
    if [ $? -ne 0 ]; then
        wt_msg "Could not create output directory:\n  $ideal_outdir\n\nAlso failed to create a fallback in /tmp.\nCheck that /tmp exists and is writable." 13
        return 1
    fi

    if [ "$actual_outdir" != "$ideal_outdir" ]; then
        wt_msg "⚠  No write permission to:\n  $WORKDIR\n\nExtracting to temporary location instead:\n  $actual_outdir\n\nYou will be asked where to move files afterwards." 14
    fi

    EXTRACT_OUTDIR="$actual_outdir"

    # ── Run extraction ────────────────────────────────────────────────────────

    clear
    hr "$box_w"
    echo "  Extracting tracks from : $EXTRACT_BASE"
    echo "  Output folder          : $EXTRACT_OUTDIR"
    hr "$box_w"; echo ""

    local track_info
    track_info=$(mkvmerge -i "$EXTRACT_SOURCE" 2>&1)

    EXTRACTED_FILES=()
    local failed_tracks=()

    while IFS= read -r line; do
        local track_id
        track_id=$(echo "$line" | sed -n 's/.*Track ID \([0-9]*\).*/\1/p')
        [ -z "$track_id" ] && continue

        local ext out
        if echo "$line" | grep -qi "video"; then
            ext="h264"
            echo "$line" | grep -qi "HEVC\|H\.265\|hevc" && ext="hevc"
            echo "$line" | grep -qi "AV1"                 && ext="av1"
            echo "$line" | grep -qi "VC-1"                && ext="vc1"
            out="$EXTRACT_OUTDIR/track${track_id}_video.${ext}"
        elif echo "$line" | grep -qi "audio"; then
            ext="mka"
            echo "$line" | grep -qi "AAC"                 && ext="aac"
            echo "$line" | grep -qi "AC-3\|AC3\|Dolby"   && ext="ac3"
            echo "$line" | grep -qi "DTS"                 && ext="dts"
            echo "$line" | grep -qi "TrueHD"              && ext="thd"
            echo "$line" | grep -qi "FLAC"                && ext="flac"
            echo "$line" | grep -qi "MP3"                 && ext="mp3"
            out="$EXTRACT_OUTDIR/track${track_id}_audio.${ext}"
        elif echo "$line" | grep -qi "subtitles"; then
            ext="sub"
            echo "$line" | grep -qi "SubRip\|SRT"         && ext="srt"
            echo "$line" | grep -qi "ASS\|SSA"            && ext="ass"
            echo "$line" | grep -qi "PGS\|HDMV"          && ext="sup"
            echo "$line" | grep -qi "VobSub"              && ext="idx"
            out="$EXTRACT_OUTDIR/track${track_id}_subtitles.${ext}"
        else
            continue
        fi

        echo "  ▶  Track $track_id → $(basename "$out")"
        mkvextract tracks "$EXTRACT_SOURCE" "${track_id}:${out}"
        local rc=$?

        if [ $rc -ne 0 ]; then
            echo "  ✗  Track $track_id failed (exit $rc)"
            failed_tracks+=("Track $track_id (exit $rc)")
            # Remove partial/empty file if mkvextract created one
            [ -f "$out" ] && [ ! -s "$out" ] && rm -f "$out"
        else
            EXTRACTED_FILES+=("$out")
        fi
        echo ""

    done <<< "$track_info"

    # ── Post-extraction report ────────────────────────────────────────────────

    echo ""; hr "$box_w"

    if [ ${#EXTRACTED_FILES[@]} -eq 0 ]; then
        echo "  ✗  No tracks were successfully extracted."
        hr "$box_w"; pause
        wt_msg "No tracks could be extracted from:\n  $EXTRACT_BASE\n\nCheck the terminal output above for details." 11
        return 1
    fi

    if [ ${#failed_tracks[@]} -gt 0 ]; then
        echo "  ⚠  ${#EXTRACTED_FILES[@]} track(s) extracted, ${#failed_tracks[@]} failed:"
        for t in "${failed_tracks[@]}"; do echo "       ✗  $t"; done
    else
        echo "  ✓  ${#EXTRACTED_FILES[@]} track(s) extracted successfully."
    fi
    hr "$box_w"; pause

    # ── Summary dialog ────────────────────────────────────────────────────────

    local track_list_msg="" i=1
    for f in "${EXTRACTED_FILES[@]}"; do
        track_list_msg+="  $i.  $(basename "$f")\n"
        (( i++ ))
    done

    local fail_note=""
    if [ ${#failed_tracks[@]} -gt 0 ]; then
        fail_note="\n⚠  ${#failed_tracks[@]} track(s) failed, see terminal output above.\n"
    fi

    local msg_h=$(( ${#EXTRACTED_FILES[@]} + 11 ))
    [ "$msg_h" -gt $(( term_h - 4 )) ] && msg_h=$(( term_h - 4 ))

    wt_msg "Extracted ${#EXTRACTED_FILES[@]} track(s) to:\n  $EXTRACT_OUTDIR\n${fail_note}\n${track_list_msg}" "$msg_h"

    # ── Move from /tmp if needed ──────────────────────────────────────────────

    if [ -n "$TMPWORK" ]; then
        offer_move "$TMPWORK" "$WORKDIR"
    fi

    return 0
}

# ══════════════════════════════════════════════════════════════════════════════
#  COMBINE FLOW
# ══════════════════════════════════════════════════════════════════════════════

do_combine() {
    if [ ${#EXTRACTED_FILES[@]} -eq 0 ]; then

        # ── Find available _tracks folders ────────────────────────────────────

        mapfile -t track_dirs < <(
            find "$WORKDIR" -maxdepth 1 -type d -name "*_tracks" | sort
        )

        if [ ${#track_dirs[@]} -eq 0 ]; then
            wt_msg "No extracted track folders found in:\n  $WORKDIR\n\n(Looking for folders named *_tracks)\n\nRun an extraction first."
            return 1
        fi

        local chosen_dir

        if [ ${#track_dirs[@]} -eq 1 ]; then
            chosen_dir="${track_dirs[0]}"
            wt_msg "Found track folder:\n  $(basename "$chosen_dir")\n\nUsing it automatically." 10
        else
            local menu_items=() i=1
            for d in "${track_dirs[@]}"; do
                menu_items+=("$i" "$(basename "$d")")
                (( i++ ))
            done
            local list_h=$(( ${#track_dirs[@]} < (term_h - 10) ? ${#track_dirs[@]} : (term_h - 10) ))
            [ "$list_h" -lt 3 ] && list_h=3
            local dir_choice
            dir_choice=$(
                whiptail --title "$TITLE: Select Track Folder" \
                    --menu "Select the extracted tracks folder to combine from:" \
                    $(( list_h + 8 )) "$box_w" "$list_h" \
                    "${menu_items[@]}" \
                    3>&1 1>&2 2>&3
            ) || return 1
            chosen_dir="${track_dirs[$((dir_choice - 1))]}"
        fi

        EXTRACT_STEM="$(basename "$chosen_dir" _tracks)"

        mapfile -t EXTRACTED_FILES < <(
            find "$chosen_dir" -maxdepth 1 -type f \
            | grep -iE '\.(mkv|h264|hevc|av1|vc1|aac|ac3|dts|thd|flac|mp3|mka|srt|ass|sup|idx|sub)$' \
            | sort
        )

        if [ ${#EXTRACTED_FILES[@]} -eq 0 ]; then
            wt_msg "No recognised track files found inside:\n  $(basename "$chosen_dir")\n\nExpected video, audio, or subtitle track files." 11
            return 1
        fi
    fi

    # ── Track checklist ───────────────────────────────────────────────────────

    local checklist_items=() i=1
    for f in "${EXTRACTED_FILES[@]}"; do
        checklist_items+=("$i" "$(basename "$f")" "ON")
        (( i++ ))
    done

    local list_h2=$(( ${#EXTRACTED_FILES[@]} < (term_h - 12) ? ${#EXTRACTED_FILES[@]} : (term_h - 12) ))
    [ "$list_h2" -lt 3 ] && list_h2=3

    local raw_selection
    raw_selection=$(
        whiptail --title "$TITLE: Select Tracks to Include" \
            --checklist \
            "Toggle with SPACE, confirm with ENTER.\nAll tracks selected by default." \
            $(( list_h2 + 10 )) "$box_w" "$list_h2" \
            "${checklist_items[@]}" \
            3>&1 1>&2 2>&3
    ) || return 1

    local selected_track_files=()
    for sel in $raw_selection; do
        sel="${sel//\"/}"
        selected_track_files+=("${EXTRACTED_FILES[$((sel - 1))]}")
    done

    if [ ${#selected_track_files[@]} -eq 0 ]; then
        wt_msg "No tracks selected, nothing to combine."
        return 1
    fi

    # ── Pre-flight: sort out where to write the output MKV ───────────────────

    local ideal_output_dir="$WORKDIR"
    local actual_output_dir

    if [ -w "$ideal_output_dir" ]; then
        actual_output_dir="$ideal_output_dir"
    else
        actual_output_dir="/tmp/mkv-tool-$$-combined"
        if ! mkdir -p "$actual_output_dir" 2>/dev/null; then
            wt_msg "No write permission to:\n  $ideal_output_dir\n\nAlso failed to create a fallback in /tmp.\nCheck that /tmp exists and is writable." 13
            return 1
        fi
        TMPWORK="$actual_output_dir"
        wt_msg "⚠  No write permission to:\n  $WORKDIR\n\nCombined MKV will be written to a temporary location:\n  $actual_output_dir\n\nYou will be asked where to move it afterwards." 14
    fi

    local output_mkv="$actual_output_dir/${EXTRACT_STEM}.combined.mkv"

    # ── Merge ─────────────────────────────────────────────────────────────────

    clear
    hr "$box_w"
    echo "  Building : $(basename "$output_mkv")"
    echo "  Writing  : $actual_output_dir"
    hr "$box_w"; echo ""
    echo "  Including ${#selected_track_files[@]} track(s):"
    for f in "${selected_track_files[@]}"; do echo "    •  $(basename "$f")"; done
    echo ""

    mkvmerge -o "$output_mkv" "${selected_track_files[@]}"
    local merge_rc=$?
    echo ""

    if [ "$merge_rc" -eq 0 ]; then
        hr "$box_w"
        echo "  ✓  Done. Output: $(basename "$output_mkv")"
        hr "$box_w"; pause
        wt_msg "Combined MKV created:\n\n  $(basename "$output_mkv")\n  in: $actual_output_dir" 11

        if [ -n "$TMPWORK" ]; then
            offer_move "$output_mkv" "$WORKDIR"
        fi
    else
        hr "$box_w"
        echo "  ✗  mkvmerge error (exit $merge_rc)."
        hr "$box_w"; pause
        wt_msg "mkvmerge encountered an error (exit $merge_rc).\n\nScroll up in the terminal to see the full output." 10
        # Clean up empty/partial output if it exists
        [ -f "$output_mkv" ] && [ ! -s "$output_mkv" ] && rm -f "$output_mkv"
        return 1
    fi
}

# ══════════════════════════════════════════════════════════════════════════════
#  DISPATCH
# ══════════════════════════════════════════════════════════════════════════════

EXTRACTED_FILES=()
EXTRACT_STEM=""

case "$main_choice" in
    1) do_extract ;;
    2) do_combine ;;
    3) do_extract && do_combine ;;
esac
