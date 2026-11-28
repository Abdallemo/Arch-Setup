source $HOME/.config/zsh_scripts/helper.sh

yay-clean() {
    if [ -z "$1" ]; then
        err "Usage: yayclean <package_name>"
        return 1
    fi
    local found=0

    for cache_dir in $(find "$HOME/.cache/yay" -maxdepth 1 -name "$1")
    do
        if [ -d "$cache_dir" ]
        then
            rm -rf "$cache_dir"
            log "✓ Removed cache for: $(basename "$cache_dir")"
            found=1
        fi
    done

    if [ "$found" -eq 0 ]; then
        err "✗ No cache folder found for: $1"
    fi
}


ff-gpu() {
    local log_level="error"
    local input=""
    local output=""


    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--verbose)
                log_level="info"
                shift
                ;;
            -*)
                err "Unknown option: $1"
                return 1
                ;;
            *)
                if [ -z "$input" ]; then
                    input="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$input" ]]; then
        err "Usage: ff-gpu [-v] input_file"
        return 1
    fi

   output="${input:h}/$(current_time)_${${input:t}%.*}.mp4"

    log "Encoding $input to ${output}..."
    # ffmpeg -hide_banner \
    #     -loglevel "$log_level" \
    #     -stats \
    #     -init_hw_device vaapi=va:/dev/dri/renderD128 \
    #     -hwaccel vaapi \
    #     -hwaccel_device va \
    #     -hwaccel_output_format vaapi \
    #     -i "$input" \
    #     -filter_hw_device va \
    #    -vf 'scale_vaapi=format=p010' \
    #     -c:v hevc_vaapi \
    #     -profile:v main10 \
    #     -rc_mode CQP \
    #     -qp 22 \
    #     -c:a aac \
    #     -b:a 192k \
    #     "$output"
    ffmpeg -hide_banner -loglevel "$log_level" -stats \
            -vaapi_device /dev/dri/renderD128 -i "$input" \
            -vf 'format=nv12,hwupload' \
	    -c:v hevc_vaapi -qp 24 -tag:v hvc1 \
	    -c:a aac -b:a 192k -movflags +faststart "$output"

        alert "GPU Encode" "$output.mp4" "$?"
}


ff-resolve() {
    local log_level="error"
    local input=""
    local output=""
    local bitrate="70M"

    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--verbose)
                log_level="info"
                shift
                ;;
            -b|--bitrate)
                bitrate="$2"
                if [[ "$bitrate" =~ ^[0-9]+$ ]]; then bitrate="${bitrate}M"; fi
                shift 2
                ;;
            *)
                if [ -z "$input" ]; then input="$1"; fi
                shift
                ;;
        esac
    done

    if [[ -z "$input" ]]; then
        err "Usage: ff-resolve [-b 70] input"
        return 1
    fi

    local dir=$(dirname "$input")
    local filename=$(basename "$input")

    output="${dir}/$(current_time)_${filename%.*}.mov"

    log "Converting $input to $output (ProRes 422 HQ for Editing)..."

    ffmpeg -hide_banner -loglevel "$log_level" -stats -i "$input" \
	    -c:v prores_ks -profile:v 3 -vendor apl0 -pix_fmt yuv422p10le \
	    -c:a pcm_s16le "$output"

    local exit_status=$?
    alert "CPU Resolve Convert" "$output" "$exit_status"
}

ff-resolve-pro() {
    local log_level="error"
    local input=""
    local output=""
    local profile="dnxhr_lb"

    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--verbose)
                log_level="info"
                shift
                ;;
            -hq|--high-quality)
                profile="dnxhr_sq"
                shift
                ;;
            -*)
                err "Unknown option: $1"
                info "-hq : Medium Bandwidth (smaller files, good for 1080p editing)"
                return 1
                ;;
            *)
                if [ -z "$input" ]; then
                    input="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$input" ]]; then
        err "Usage: ff-resolve-pro [-v] [-hq] input_file"
        return 1
    fi

    local dir=$(dirname "$input")
    local filename=$(basename "$input")

    output="${dir}/$(current_time)_${filename%.*}.mov"

    log "Converting $input to $output for DaVinci Resolve..."
    info "Profile: $profile"

    ffmpeg -hide_banner \
        -loglevel "$log_level" \
        -stats \
        -init_hw_device vaapi=va:/dev/dri/renderD128 \
        -hwaccel vaapi \
        -hwaccel_output_format yuv420p \
        -i "$input" \
        -c:v dnxhd \
        -profile:v "$profile" \
        -pix_fmt yuv422p \
        -c:a pcm_s16le \
        "$output"

    local exit_status=$?
    alert "Resolve Convert" "$output" "$exit_status"
}

ff-cpu() {
    local log_level="error"
    local input=""
    local output=""

    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--verbose)
                log_level="info"
                shift
                ;;
            -*)
                err "Unknown option: $1"
                return 1
                ;;
            *)
                if [ -z "$input" ]; then
                    input="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$input" ]]; then
        err "Usage: ff-cpu [-v] input_file "
        return 1
    fi

       output="${input:h}/$(current_time)_${${input:t}%.*}.mp4"

    log "Encoding $input to ${output} (CPU x265/HEVC)..."
    ffmpeg -hide_banner -loglevel "$log_level" -stats -i "$input" \
	    -c:v libx265 -crf 20 -preset medium -pix_fmt yuv420p -tag:v hvc1 \
	    -c:a aac -b:a 192k -movflags +faststart "$output"
    local exit_status=$?
    alert "CPU Encode" "$output.mp4" "$exit_status"
}

ff-mp3() {
    local log_level="error"
    local input=""
    local output=""

    while [ $# -gt 0 ]; do
        case "$1" in
            -v|--verbose)
                log_level="info"
                shift
                ;;
            -*)
                err "Unknown option: $1"
                return 1
                ;;
            *)
                if [ -z "$input" ]; then
                    input="$1"
                fi
                shift
                ;;
        esac
    done

    if [[ -z "$input" ]]; then
        err "Usage: ff-mp3 [-v] input_file "
        return 1
    fi

    local dir=$(dirname "$input")
    local filename=$(basename "$input")

    output="${dir}/$(current_time)_${filename%.*}.mp3"
    log "Extracting audio from $input to ${output}..."
    ffmpeg -hide_banner \
    -loglevel "$log_level" \
    -stats \
    -i "$input" \
    -vn \
    -c:a libmp3lame \
    -q:a 2 \
    "$output"
    local exit_status=$?
    alert "Audio Rip" "$output.mp3" "$exit_status"
}

gh-push(){
    local commit="$1"
    if [ -z "$commit" ]; then
        err "Usage: gh-push \"message\""
        return 1
    fi

    git add . &&  git commit -m "$commit" &&  git push
}

db-bak() {
    local service="$1"
    local timestamp=$(date +%Y%m%d_%H%M)
    local file="backup_${service}_${timestamp}.sql"

    if [[ -z "$service" ]]; then
        err "Error: Service name required."
        info "Usage: db-bak <service_name>"
        return 1
    fi

    if [[ -f "$file" ]]; then
        err "Error: Backup for this minute already exists ($file)."
        return 1
    fi

    log "Dumping $service to $file..."

    if pg_dump --clean --if-exists --no-owner --no-privileges "service=${service}" > "$file"; then
        log "Success: Created $file"
    else
        err "Dump failed. Cleaning up empty file..."
        rm -f "$file"
        return 1
    fi
}

db-restore() {
    local service="$1"
    local file="$2"

    if [[ -z "$service" || -z "$file" ]]; then
        err "Usage: db-restore <service_name> <backup_file.sql>"
        return 1
    fi

    if [[ ! -f "$file" ]]; then
        err "Error: File '$file' not found."
        return 1
    fi

    warn "Warning: This will overwrite data in service: $service"
    info  "Continue? (y/n): "
    read -r confirmation
    if [[ "$confirmation" != "y" ]]; then
        err "Restore cancelled."
        return 0
    fi

    info "Restoring $file to $service..."

    if psql "service=${service}" < "$file"; then
        log "Success: $service has been restored from $file"
    else
        err "Error: Restore failed."
        return 1
    fi
}

au-test(){
    local duration="${1:-5}"
    local file_name="test_mic.wav"

    if [[ "$1" == "-p" ]]; then
        if [[ -f "$file_name" ]]; then
            aplay "$file_name"
            return 0
        else
            err "Error: No record found at $file_name"
            return 1
        fi
    fi

    if [[ ! "$duration" =~ ^[0-9]+$ ]]; then
        err "Error: '$duration' is not a valid number."
        info "Usage: au-test [duration_in_sec] or au-test -p"
        return 1
    fi

    arecord --format=cd --duration=${duration} ${file_name} && aplay ${file_name}
}


yt-download() {
    local url=""
    local upload_location="$HOME/Videos/YtDownloads/%(uploader)s - %(title)s.%(ext)s"
    local extra_opts=()
    local audio_opts=()
    local cookies=(
        --cookies-from-browser
        brave
    )
    local recode_opts=(--recode-video mp4)

    while (( $# )); do
        case "$1" in
            -a|--audio)
                audio_opts=(
                    -x
                    --audio-format mp3
                    --audio-quality 0
                )
                recode_opts=()
                shift
                ;;
            -*)
                extra_opts+=("$1")
                if [[ -n "$2" && "$2" != -* ]]; then
                    extra_opts+=("$2")
                    shift 2
                else
                    shift
                fi
                ;;
            *)
                url="$1"
                shift
                ;;
        esac
    done

    if [[ -z "$url" ]]; then
        err "Usage: yt-download [yt-dlp options] [-a/--audio] <url>"
        return 1
    fi

    mkdir -p "$HOME/Videos/YtDownloads"

    yt-dlp \
        "${cookies[@]}" \
        -N 8 \
        --quiet --progress \
        --newline \
        --restrict-filenames \
        -o "$upload_location" \
        --exec 'echo -e "\n\033[0;32m{}"' \
        "${recode_opts[@]}" \
        "${audio_opts[@]}" \
        "${extra_opts[@]}" \
        "$url"
    alert "Youtube Download" "" "$?"
}
ff-social () {
    local log_level="error"
    local input=""
    local output=""
    while [ $# -gt 0 ]
    do
        case "$1" in
            (-v | --verbose) log_level="info"
                shift ;;
            (-*) err "Unknown option: $1"
                return 1 ;;
            (*) if [ -z "$input" ]
                then
                    input="$1"
                fi
                shift ;;
        esac
    done

    if [[ -z "$input" ]]
    then
        err "Usage: ff-social [-v] input_file"
        return 1
    fi

    output="${input:h}/SOCIAL_$(current_time)_${${input:t}%.*}.mp4"
    log "Encoding $input to Social-friendly MP4 (Target < 30MB)..."


    ffmpeg -hide_banner -loglevel "$log_level" -stats \
        -init_hw_device vaapi=va:/dev/dri/renderD128 -hwaccel vaapi -hwaccel_device va -hwaccel_output_format vaapi \
        -i "$input" \
        -filter_hw_device va -vf 'scale_vaapi=format=nv12' \
        -c:v hevc_vaapi \
        -rc_mode VBR -b:v 2M -maxrate 3M -bufsize 6M \
        -c:a aac -b:a 128k "$output"

    local exit_status=$?
    alert "Social Encode" "$output" "$exit_status"
}

ff-cut () {
    local input=""
    local start="00:00:00"
    local duration=""
    local output=""

    if [[ $# -lt 2 ]]; then
        err "Usage: ff-cut <input_file> <duration_seconds> [start_timestamp]"
        return 1
    fi

    input="$1"
    duration="$2"
    [[ -n "$3" ]] && start="$3"

    local clean_start="${start//:/_}"
    output="${input:h}/CUT_${clean_start}_${input:t}"

    log "Snipping $duration seconds from $input starting at $start..."


    ffmpeg -hide_banner -loglevel error -stats \
        -ss "$start" -i "$input" -t "$duration" -c copy "$output"

    local exit_status=$?
    alert "Quick Cut" "$output" "$exit_status"
}

pdf-comp(){
    local input="$1"
    local output="$2"

    if [[ -z "$input" ]]; then
        err "Usage: pdf-comp input_file"
        return 1
    fi

    output="$(current_time)_${input%.*}.pdf"

    gs -sDEVICE=pdfwrite \
    -dCompatibilityLevel=1.4 \
    -dPDFSETTINGS=/printer \
    -dNOPAUSE \
    -dQUIET \
    -dBATCH \
    -sOutputFile="$output" \
    "$input"
}

docx-comp() {
    local input="$1"
    local output="$(current_time)_${input%.*}.docx"

    if [[ -z "$input" ]]; then
        err "Usage: docx-comp input.docx "
        return 1
    fi

    local tmp_dir=$(mktemp -d)

    unzip -q "$input" -d "$tmp_dir"

    if [ -d "$tmp_dir/word/media" ]; then
        find "$tmp_dir/word/media" -type f -regex '.*\.\(jpg\|jpeg\|png\)' \
            -exec mogrify -resize 2000x2000\> -strip -quality 85 {} +
    fi

    (cd "$tmp_dir" && zip -rq - .) > "$output"

    rm -rf "$tmp_dir"

    log "Compressed docx saved as ${output}.docx"
}


ff-whisper-audio() {
    local log_level="error"
    local input=""
    local output=""

    while (( $# )); do
        case "$1" in
            -*)
                err "Unknown option: $1"
                return 1
                ;;
            *)
                if [[ -z "$input" ]]; then
                    input="$1"
                else
                    output="$1"
                fi
                shift
                ;;
        esac
    done

    [[ -z "$input" || -z "$output" ]] && {
        err "Usage: ff-whisper-audio  input_file output.wav"
        return 1
    }

    # Added -af (audio filter) with loudnorm and silenceremove
    ffmpeg -y -nostdin \
        -hide_banner \
        -loglevel "$log_level" \
        -stats \
        -i "$input" \
        -af "loudnorm=I=-16:TP=-1.5:LRA=11,silenceremove=start_periods=1:start_duration=0.5:start_threshold=-40dB:detection=rms:stop_periods=-1:stop_duration=1.5:stop_threshold=-40dB" \
        -ar 16000 \
        -ac 1 \
        -c:a pcm_s16le \
        "$output"
}

whisper() {
    local input=""
    local model_alias="sm-en"
    local model=""
    local output=""
    local lang="auto"

    while (( $# )); do
        case "$1" in
            -m|--model)
                if [[ -n "$2" && "$2" != -* ]];then
                    model_alias="$2"
                    shift 2
                else
                    err "Error: -m requires a model name."
                    return 1
                fi
                ;;
            -l|--language)
                if [[ -n "$2" && "$2" != -* ]];then
                    lang="$2"
                    shift 2
                else
                    err "Error: -l requires a language name."
                    return 1
                fi
                ;;
            -*)
                err "Unknown option: $1"
                info "Usage: whisper [-m model] <input_file>"
                return 1
                ;;
            *)
                input="$1"
                shift
                ;;
        esac
    done

    case "$model_alias" in
        sm-en)
            model="/usr/share/whisper.cpp-model-small.en/ggml-small.en.bin"
            ;;
        md-en)
            model="/usr/share/whisper.cpp-model-medium.en/ggml-medium.en.bin"
            ;;
        sm)
            model="/usr/share/whisper.cpp-model-small/ggml-small.bin"
            ;;
        md)
            model="/usr/share/whisper.cpp-model-medium/ggml-medium.bin"
            ;;
        lg)
            model="/usr/share/whisper.cpp-model-large-v3/ggml-large-v3.bin"
            ;;
        *)
            info "Available models: * sm-en: small model (English)
                              * md-en: medium model (English)
                              * sm:    small model (Multilingual)
                              * md:    medium model (Multilingual)
                              * lg:    large-v3 model (Multilingual)"
            return 1
            ;;
    esac

    if [[ -z "$input" ]]; then
        err "No input file provided"
        info "Usage: whisper [options] input.wav"
        return 1
    fi

    output="${input%.*}"
   case "$input" in
       *.mp4|*.mov|*.mkv)
           log "Detected video input → extracting & normalizing for Whisper"
           tmp1=$(make_tmp wav)
           trap 'rm -f "$tmp1"' EXIT

           ff-whisper-audio "$input" "$tmp1" || return 1
           input="$tmp1"
           ;;
       *.mp3|*.wav|*.m4a|*.ogg|*.opus)
           log "Detected audio input → normalizing for Whisper"
           tmp1=$(make_tmp wav)
           trap 'rm -f "$tmp1"' EXIT

           ff-whisper-audio "$input" "$tmp1" || return 1
           input="$tmp1"
           ;;
       *)
           err "Unsupported input format: $input"
           return 1
           ;;
   esac

    local start=$(date +%s)
    whisper-cli \
        -m "$model" \
        -f "$input" \
        -l "$lang" \
        -otxt \
        -of "$output"

    local exit_status=$?
    alert "Transcribe Finished" "$output.txt"  "$exit_status" "Whisper"
    echo "Took $(( $(date +%s) - start ))s"
}


devdump(){
    local dev="$1"

    if [[ -z "$dev" ]];then
        err "No device name provided"
        info "Usage: peek /dev/..."
        return 1
    fi

    if [[ ! -e "$dev" ]]; then
        err "Error: $dev not found."
        return 1
    fi

    sudo hexdump -C "$dev"


}


lsf (){
    local target="${1:-.}"

    find "$target" -maxdepth 1 -type f -exec lsd -l {} +
}
getmem(){
    local mode=${1:-m}

    while (( $# )); do
        case "$1" in
            -a)
                free -m | awk '/Mem:|Swap:/ {total += $2} END {print int(total / 1000) " GB Total"}'
                return 0
                ;;
            -m)
                free -m | awk '/Mem:/ {print int($2 / 1000) " GB"}'
                return 0
                ;;
            -*)
                err "Unknown option: $1"
                return 1
                ;;
        esac
    done
    free -m | awk '/Mem:/ {print int($2 / 1000) " GB"}'
}

getethr(){
lspci -k | grep -A 3 Ethernet
}


getcfg() {
    local key=$1
    [[ -z "$key" ]] && return 1
    local locations=("/etc" "$HOME/.config" "/usr/share" "/usr/local/share")

    grep -rI "^[[:space:]]*${key}[=: ][^\$]" "${locations[@]}" 2>/dev/null
}

sysdrivers() {

    log "SYSTEM & KERNEL"
    {
        echo "Kernel: $(uname -rm)"
        lspci -k | grep -A 2 -i vga | sed -E 's/^\s*//'

        local rebar_size=$(lspci -v -s "$gpu_addr" | grep "Memory at" | grep "prefetchable" | grep -oE "size=[0-9]+[MG]" | head -n 1)
        [[ -n "$rebar_size" ]] && echo "Resizable BAR: [$rebar_size]" || echo "Resizable BAR: Hidden"


    } | column -t -s ":" | sed 's/^/  /'


    echo ""
    log "OPENGL (MESA)"
    if command -v glxinfo &> /dev/null; then
        glxinfo | grep -E "OpenGL version|Device" | sed -E 's/ string//; s/^\s*//' | column -t -s ":" | sed 's/^/  /'
    else
        warn "mesa-utils not installed"
    fi

    echo ""
    log "VULKAN"
    if command -v vulkaninfo &> /dev/null; then

        vulkaninfo --summary | grep -E "deviceName|driverName|driverInfo" | sed -E 's/^\s*//' | column -t -s "=" | sed 's/^/  /'
    else
        warn "vulkan-tools not installed"
    fi

    echo ""
    log "COMPUTE (ROCm/OpenCL)"
    if command -v rocminfo &> /dev/null; then
        rocminfo | grep "Marketing Name" | head -n 2 | sed -E 's/^\s*//' | column -t -s ":" | sed 's/^/  /'
    else
        err "ROCm/OpenCL runtime not detected"
    fi
}

runtime () {
    local start=$(date +%s)

    trap 'local end=$(date +%s); echo -e "\nTook $((end - start))s"; trap - INT; return' INT

    bash -c "$*"

    local end=$(date +%s)
    echo "Took $((end - start))s"

    trap - INT
}

runtime_sm () {
    local start=$(date +%s)
    "$@"
    echo "Took $(( $(date +%s) - start ))s"
}



kreload() {
    while (( $# )); do
        case "$1" in
            -f|--f)
                systemctl --user restart plasma-plasmashell
                log "done"
                return 0
                ;;
            -*)
                err "Unknown option: $1"
                return 1
                ;;
            *)
                kbuildsycoca6 --noincremental
                log "done"
                return 0
                ;;
            esac
    done

}
gh-commit(){
  local message="Write a git commit message for my git status and git diff using this exact format:

  [One-line summary title]


   - [Concise change description]
   - [Concise change description]


  Rules:
   - Use only - for bullets (no numbers).
   - Use plain, readable English (no buzzwords or overselling).
   - Keep it direct, human, and concise.
   - Do Justice for the complexty of the work . "
   gemini "$message"
}

logout(){
    qdbus6 org.kde.Shutdown /Shutdown logout
}
reboot(){
    qdbus6 org.kde.Shutdown /Shutdown logoutAndReboot
}
shutdown(){
    qdbus6 org.kde.Shutdown /Shutdown logoutAndShutdown
}

# gen-rand-dir() {

#     local day=$(date +%a)
#     local prefix="tmp-$day-"

#     local last_num=$(ls -d ${prefix}[0-9][0-9][0-9] 2>/dev/null | \
#                      grep -oE '[0-9]{3}$' | \
#                      sort -n | tail -1)

#     last_num=${last_num:-0}

#     local next_num=$(printf "%03d" $((10#$last_num + 1)))
#     local dirname="${prefix}${next_num}"


#     if mkdir "$dirname" 2>/dev/null; then
#         echo "Created: $dirname"
#     else
#         echo "Error: Could not create '$dirname'. Does it already exist?"
#     fi
# }




_get_next_dir() {
    local day=$(date +%a)
    local prefix="tmp-$day-"

    local last_num=$(ls -d ${prefix}[0-9][0-9][0-9] 2>/dev/null | \
                     grep -oE '[0-9]{3}$' | \
                     sort -n | tail -1)

    last_num=${last_num:-0}
    local next_num=$(printf "%03d" $((10#$last_num + 1)))
    local dirname="${prefix}${next_num}"

    if mkdir "$dirname" 2>/dev/null; then
        echo "$dirname"
    else
        return 1
    fi
}

gen-rand-dir() {
    local lang="none"

    while (( $# )); do
        case "$1" in
            -g|--go)     lang="go"; shift ;;
            -p|--python) lang="python"; shift ;;
            *) shift ;;
        esac
    done

    local new_dir
    new_dir=$(_get_next_dir)

    if [ -z "$new_dir" ]; then
        echo "Error: Failed to create directory."
        return 1
    fi

    echo "Created and entering: $new_dir"
    cd "$new_dir" || return

    case "$lang" in
        "go")
            go mod init "$new_dir" 2>/dev/null
            cat <<EOF > main.go
package main
import "fmt"

func main() {
    fmt.Println("Hello World")
}
EOF
            echo "Added Go boilerplate."
            ;;
        "python")
            cat <<EOF > main.py
def main():
    print("Hello World")

if __name__ == "__main__":
    main()
EOF
            echo "Added Python boilerplate."
            ;;
    esac
}
setup_ollama_rdna2(){
  echo -e "[Service]\nEnvironment=\"HSA_OVERRIDE_GFX_VERSION=10.3.0\"" | sudo tee /etc/systemd/system/ollama.service.d/override.conf
}

gccrun() {
    local out=${1%.*}
    gcc "$1" -o "$out" && "./$out"
}

g++run() {
    local out=${1%.*}
    g++ "$1" -o "$out" && "./$out"
}


# backup start##
#
BAK_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/bak"
STORE="$BAK_HOME/files"
INDEX="$BAK_HOME/index.tsv"

next_backup_id() {
    if [[ ! -s "$INDEX" ]]; then
        echo 1
    else
        awk -F'\t' 'END { print $1 + 1 }' "$INDEX"
    fi
}

create_backup() {
    local input="$1"

    [[ ! -e "$input" ]] && {
        err "'$input' does not exist"
        return 1
    }

    local timestamp
    timestamp=$(current_time)

    local name
    name=$(basename "$input")

    if [[ -f "$input" ]]; then
        local stored="${timestamp}-${name}"

        cp -- "$input" "$STORE/$stored"
        local id
        id=$(next_backup_id)

        printf "%s\t%s\tfile\t%s\t%s\n" \
            "$id" \
            "$timestamp" \
            "$(realpath "$input")" \
            "$stored" \
            >> "$INDEX"
        echo "Backed up file -> $stored"

    elif [[ -d "$input" ]]; then
        local stored="${timestamp}-${name}.tar.zst"

        tar --zstd -cf "$STORE/$stored" -C "$(dirname "$input")" "$name"

        local id
        id=$(next_backup_id)

        printf "%s\t%s\tdir\t%s\t%s\n" \
            "$id" \
            "$timestamp" \
            "$(realpath "$input")" \
            "$stored" \
            >> "$INDEX"
        echo "Backed up directory -> $stored"
    fi
}

list_backups() {
    if [[ ! -s "$INDEX" ]]; then
        echo "No backups."
        return
    fi

    printf "ID\tTIME\tTYPE\tPATH\tFILE\n"
    column -t -s $'\t' "$INDEX"
}

restore_backup() {
    local target="$1"

    [[ -z "$target" ]] && {
        err "Missing filename."
        return 1
    }

    local line

    line=$(awk -F'\t' -v id="$target" '$1 == id' "$INDEX")

    [[ -z "$line" ]] && {
        err "No backup found."
        return 1
    }

    IFS=$'\t' read -r id time type original stored <<<"$line"

    if [[ "$type" == "file" ]]; then
        cp "$STORE/$stored" "./${target}.bak"
        echo "Restored to ./${target}.bak"
    else
        tar -xf "$STORE/$stored"
        mv "$target" "${target}.bak"
        echo "Restored to ./${target}.bak"
    fi
}

usage() {
    cat <<EOF
Usage:
    bak <file|directory>      Create backup
    bak -l                    List backups
    bak -r <name>             Restore latest backup
    bak -d <name>             Delete latest backup
EOF
}
delete_backup() {
    local target="$1"

    [[ -z "$target" ]] && {
        err "Missing filename"
        return 1
    }

    local line
    line=$(awk -F'\t' -v id="$target" '$1 == id' "$INDEX")

    [[ -z "$line" ]] && {
        err "No backup found for: $target"
        return 1
    }

    IFS=$'\t' read -r id timestamp type original stored <<< "$line"

    rm -i "$STORE/$stored"


    awk -F'\t' -v id="$id" '
        $1 != id
    ' "$INDEX" > "$INDEX.tmp" && mv "$INDEX.tmp" "$INDEX"

    echo "Removed backup: $stored"
}

bak() {
    [[ -d "$STORE" ]] || mkdir -p "$STORE"
    [[ -f "$INDEX" ]] || : > "$INDEX"

    case "$1" in
        -l|--list)
            list_backups
            ;;

        -r|--restore)
            shift
            restore_backup "$1"
            ;;

        -d|--delete)
            shift
            delete_backup "$1"
            ;;

        -h|--help)
            usage
            ;;

        "")
            usage
            ;;

        *)
            create_backup "$1"
            ;;
    esac
}
# backup end##

cmi() {
    [ -f CMakeLists.txt ] || {
        echo "CMakeLists.txt not found"
        return 1
    }

    cmake -B build \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$HOME/.local" &&
    cmake --build build -j"$(nproc)" &&
    cmake --install build
}

dns-toggle() {
    local current
    current=$(nmcli -g ipv4.dns con show "Wired connection 1")

    if [[ "$current" == *"1.9.1.9"* ]]; then
        sudo nmcli con mod "Wired connection 1" ipv4.dns "8.8.8.8 1.1.1.1"
    else
        sudo nmcli con mod "Wired connection 1" ipv4.dns "1.9.1.9 1.1.1.1"
    fi

    sudo nmcli con up "Wired connection 1" && echo "DNS now: $(nmcli -g ipv4.dns con show "Wired connection 1")"
}
