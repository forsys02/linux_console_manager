#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════
#  explorer.sh — 파일 탐색기 스튜디오 [exms]
#
#  go.sh 의 공통 TUI 코어(_tui_*)와 스튜디오 함수(fsms/sslms/prms/...)
#  문법을 그대로 내재화한 독립 실행본.
#  (go.sh 의 explorer() 래퍼가 srt.byus.net 에서 받아 $HOME 에 두고 실행)
#
#  · 탐색 : ↑↓/j/k · PgUp/PgDn · ←→ · Home/End · BackSpace(상위)
#  · 보기 : [1]이름순 [2]시간순 [3]크기순 탭 · 숨김 토글 · 링크/실행색 구분
#  · 작업 : [4]선택작업 탭 — 복사·이동·삭제·이름변경·정보·편집·보기·하위검색
#  · 안전 : 모든 경로 인용 + `--` · 삭제는 절대경로 재확인 · 실패해도 목록 유지
#
#  화면 하단 [key] 범례와 ? 도움말에 전체 조작법이 나온다.
# ═══════════════════════════════════════════════════════════════════════

# ==============================================================================
# 공통 TUI 코어 (_tui_*) — go.sh 와 동일 (standalone 대응)
# - Midnight Slate / Ocean 256-color + 16-color 폴백, EUC-KR/UTF-8 혼용 대응
# - 연관배열 미사용 · 서브셸 없는 fit · 무깜빡임 델타 렌더
# ==============================================================================

_tui_theme_init() {
    local _is256=0
    case "${COLORTERM:-}" in
        truecolor|24bit) _is256=1 ;;
        *)
            case "${TERM:-}" in
                *256color*|*truecolor*|*direct*|xterm*|screen*|tmux*|alacritty|kitty|wezterm|foot*)
                    _is256=1 ;;
            esac
            ;;
    esac

    _TUI_IS256="$_is256"
    _TUI_RST='\033[0m'
    if [ "$_is256" = "1" ]; then
        _TUI_HDR_BG='\033[48;5;236;38;5;255m'
        _TUI_HDR_ACC='\033[48;5;236;1;38;5;81m'
        _TUI_HDR_DIM='\033[48;5;236;38;5;249m'
        _TUI_HDR_OK='\033[48;5;236;1;38;5;114m'
        _TUI_HDR_WARN='\033[48;5;236;1;38;5;221m'
        _TUI_HDR_ERR='\033[48;5;236;1;38;5;203m'
        _TUI_TAB_ON='\033[48;5;31;1;38;5;255m'
        _TUI_TAB_OFF='\033[48;5;235;38;5;250m'
        _TUI_DIV='\033[38;5;240m'
        _TUI_COL_HDR='\033[1;38;5;117m'
        _TUI_SEL_BG='\033[48;5;24;1;38;5;255m'
        _TUI_SEL_OK='\033[48;5;24;1;38;5;120m'
        _TUI_RUN_ROW='\033[48;5;22;38;5;255m'
        _TUI_OK='\033[1;38;5;114m'
        _TUI_WARN='\033[1;38;5;221m'
        _TUI_ERR='\033[1;38;5;203m'
        _TUI_INFO='\033[38;5;81m'
        _TUI_MAG='\033[38;5;183m'
        _TUI_DIM='\033[38;5;245m'
        _TUI_KEY='\033[1;38;5;222m'
        _TUI_MSG='\033[1;38;5;114m'
    else
        _TUI_HDR_BG='\033[44;1;37m'
        _TUI_HDR_ACC='\033[44;1;36m'
        _TUI_HDR_DIM='\033[44;0;37m'
        _TUI_HDR_OK='\033[44;1;32m'
        _TUI_HDR_WARN='\033[44;1;33m'
        _TUI_HDR_ERR='\033[44;1;31m'
        _TUI_TAB_ON='\033[46;1;30m'
        _TUI_TAB_OFF='\033[0;37m'
        _TUI_DIV='\033[0;36m'
        _TUI_COL_HDR='\033[1;37m'
        _TUI_SEL_BG='\033[44;1;37m'
        _TUI_SEL_OK='\033[44;1;92m'
        _TUI_RUN_ROW='\033[42;1;37m'
        _TUI_OK='\033[1;32m'
        _TUI_WARN='\033[1;33m'
        _TUI_ERR='\033[1;31m'
        _TUI_INFO='\033[0;36m'
        _TUI_MAG='\033[0;35m'
        _TUI_DIM='\033[0;37m'
        _TUI_KEY='\033[1;33m'
        _TUI_MSG='\033[1;32m'
    fi
}

_tui_detect_env() {
    _tui_theme_init
    _TUI_ENC="utf8"
    local _loc="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
    case "$_loc" in
        *[Ee][Uu][Cc]*[Kk][Rr]*|*[Kk][Ss][Cc]*|*[Cc][Pp]949*) _TUI_ENC="euckr" ;;
    esac
    _TUI_HOST=$(hostname -s 2>/dev/null || hostname 2>/dev/null || echo "linux")

    local _TS_LINES="" _TS_COLS=""
    if declare -f _get_term_size >/dev/null 2>&1; then _get_term_size; fi
    _TUI_ROWS="${_TS_LINES:-$(tput lines 2>/dev/null || echo 24)}"
    _TUI_COLS="${_TS_COLS:-$(tput cols 2>/dev/null || echo 100)}"
    case "$_TUI_ROWS" in ''|*[!0-9]*) _TUI_ROWS=24 ;; esac
    case "$_TUI_COLS" in ''|*[!0-9]*) _TUI_COLS=100 ;; esac
    [ "$_TUI_ROWS" -lt 16 ] && _TUI_ROWS=16
    [ "$_TUI_COLS" -lt 76 ] && _TUI_COLS=76
    _TUI_LIST_MAX=$((_TUI_ROWS - 9))
    [ "$_TUI_LIST_MAX" -lt 6 ] && _TUI_LIST_MAX=6

    local _w=$((_TUI_COLS - 2)) _dc="─"
    [ "$_TUI_ENC" = "euckr" ] && _dc="-"
    [ "$_w" -gt 120 ] && _w=120
    _TUI_DIV_LINE=$(awk -v n="$_w" -v c="$_dc" 'BEGIN{for(i=0;i<n;i++) printf "%s", c}')
}

_tui_p() {
    local _fmt="$1"
    shift
    printf "$_fmt" "$@"
}

_tui_fit() {
    local _s="$1" _max="$2" _do_pad="${3:-1}"
    _s="${_s//$'\r'/}"
    _s="${_s//$'\n'/ }"
    [ "$_max" -lt 2 ] && _max=2
    local _clen=${#_s} _blen _dw _pad="" _i _old_lc="${LC_ALL-__UNSET__}"
    LC_ALL=C
    _blen=${#_s}
    if [ "$_old_lc" = "__UNSET__" ]; then unset LC_ALL; else LC_ALL="$_old_lc"; fi
    if [ "$_blen" -eq "$_clen" ]; then
        _dw=$_clen
        if [ "$_dw" -gt "$_max" ]; then
            _s="${_s:0:$((_max - 1))}~"
            _dw=$_max
        fi
    else
        if [ "$_TUI_ENC" = "utf8" ]; then
            _dw=$(( (_blen - _clen) / 2 + _clen ))
        else
            _dw=$_blen
        fi
        if [ "$_dw" -gt "$_max" ]; then
            local _out="" _ow=0 _ch _cb _cw
            _i=0
            while [ "$_i" -lt "$_clen" ]; do
                _ch="${_s:$_i:1}"
                LC_ALL=C; _cb=${#_ch}
                if [ "$_old_lc" = "__UNSET__" ]; then unset LC_ALL; else LC_ALL="$_old_lc"; fi
                [ "$_cb" -gt 1 ] && _cw=2 || _cw=1
                if [ $((_ow + _cw + 1)) -gt "$_max" ]; then
                    _out="${_out}~"
                    _ow=$((_ow + 1))
                    break
                fi
                _out="${_out}${_ch}"
                _ow=$((_ow + _cw))
                _i=$((_i + 1))
            done
            _s="$_out"
            _dw="$_ow"
        fi
    fi
    if [ "$_do_pad" = "1" ]; then
        while [ "$_dw" -lt "$_max" ]; do
            _pad="${_pad} "
            _dw=$((_dw + 1))
        done
    fi
    _TUI_FIT_OUT="${_s}${_pad}"
}

_tui_enter() {
    tput civis 2>/dev/null
    stty -echo 2>/dev/null
    printf '\033[2J\033[H'
}

_tui_leave() {
    tput cnorm 2>/dev/null
    stty sane 2>/dev/null
    printf '\033[2J\033[H'
}

_tui_pause() {
    local _msg="${1:-아무 키나 누르면 탐색기로 돌아갑니다...}"
    _tui_p "\n${_TUI_WARN}[%s]${_TUI_RST}" "$_msg"
    IFS= read -rsn1 _ </dev/tty
}

_tui_confirm() {
    local _prompt="$1" _ans=""
    _tui_p "\n${_TUI_ERR}⚠ %s${_TUI_RST} [y/N]: " "$_prompt"
    IFS= read -r _ans </dev/tty
    case "$_ans" in
        y|Y|yes|YES) return 0 ;;
        *) return 1 ;;
    esac
}

_tui_read_key() {
    local _k="" _k2="" _k3="" _k4="" _tmo="0.05"
    [ "${BASH_VERSINFO[0]:-3}" -lt 4 ] && _tmo="1"
    _TUI_K=""
    [ "${_TUI_ABORT:-0}" = "1" ] && { _TUI_K="QUIT"; return 0; }
    IFS= read -rsn1 _k </dev/tty || { _TUI_K="QUIT"; return 0; }
    [ "${_TUI_ABORT:-0}" = "1" ] && { _TUI_K="QUIT"; return 0; }
    if [ "$_k" = $'\x1b' ]; then
        if IFS= read -rsn1 -t "$_tmo" _k2 </dev/tty; then
            if [ "$_k2" = "[" ] || [ "$_k2" = "O" ]; then
                IFS= read -rsn1 -t "$_tmo" _k3 </dev/tty
                case "$_k3" in
                    A) _TUI_K="UP" ;;
                    B) _TUI_K="DOWN" ;;
                    C) _TUI_K="RIGHT" ;;
                    D) _TUI_K="LEFT" ;;
                    H) _TUI_K="HOME" ;;
                    F) _TUI_K="END" ;;
                    5) IFS= read -rsn1 -t "$_tmo" _k4 </dev/tty; _TUI_K="PGUP" ;;
                    6) IFS= read -rsn1 -t "$_tmo" _k4 </dev/tty; _TUI_K="PGDN" ;;
                    1) IFS= read -rsn1 -t "$_tmo" _k4 </dev/tty; _TUI_K="HOME" ;;
                    4) IFS= read -rsn1 -t "$_tmo" _k4 </dev/tty; _TUI_K="END" ;;
                    3) IFS= read -rsn1 -t "$_tmo" _k4 </dev/tty; _TUI_K="DELK" ;;
                    *) _TUI_K="NONE" ;;
                esac
            elif [ "$_k2" = $'\x1b' ]; then
                _TUI_K="ESC"
            else
                _TUI_K="NONE"
            fi
        else
            _TUI_K="ESC"
        fi
    elif [ -z "$_k" ]; then
        _TUI_K="ENTER"
    elif [ "$_k" = $'\t' ]; then
        _TUI_K="TAB"
    else
        _TUI_K="$_k"
    fi
}

_tui_render_tabs() {
    local _cur="$1"
    shift
    local _i=1 _lbl
    for _lbl in "$@"; do
        if [ "$_i" = "$_cur" ]; then
            _tui_p "${_TUI_TAB_ON} [%d]%s ${_TUI_RST} " "$_i" "$_lbl"
        else
            _tui_p "${_TUI_TAB_OFF} [%d]%s ${_TUI_RST} " "$_i" "$_lbl"
        fi
        _i=$((_i + 1))
    done
    printf '\033[K\n'
}

# ==============================================================================
# 표시 / 경로 / 정렬 헬퍼
# ==============================================================================

_EX_ESC_N='\n'      # 개행  → 목록에서 \n 으로 보이게 (한 줄 유지)
_EX_ESC_T='\t'
_EX_ESC_R='\r'

# 전역 상태 기본값 (explorer() 진입 시 다시 초기화)
_EX_HIDDEN=0; _EX_TAB=1; _EX_CUR=0; _EX_TOP=0; _EX_PAGES=1
_EX_ITEMS=(); _EX_TYPES=(); _EX_MODES=()
_EX_MSG=''; _EX_NDIR=0; _EX_NFILE=0

_ex_safe_name() {
    local s=$1
    s=${s//$'\n'/$_EX_ESC_N}
    s=${s//$'\t'/$_EX_ESC_T}
    s=${s//$'\r'/$_EX_ESC_R}
    REPLY=$s
}

# _hsize 바이트 → REPLY (12 B / 1.2K / 1.5M / 3.4G)
_hsize() {
    local b=$1 v f=0 u=0 d s
    case $b in ''|*[!0-9]*) REPLY='?'; return 0 ;; esac
    if [ "$b" -lt 1024 ]; then REPLY="$b B"; return 0; fi
    v=$b
    while [ $v -ge 1024 ] && [ $u -lt 3 ]; do f=$(( v % 1024 )); v=$(( v / 1024 )); u=$(( u + 1 )); done
    d=$(( f * 10 / 1024 ))
    case $u in 1) s=K;; 2) s=M;; *) s=G;; esac
    REPLY="$v.$d$s"
}

_ex_join() {
    if [ "$1" = / ]; then REPLY="/$2"; else REPLY="$1/$2"; fi
}

# _ex_abs "입력" "기준"  →  _EX_ABS (~ 확장 · cd -P 로 심볼릭/.. 해석 · 존재 확인)
_ex_abs() {
    local in=$1 base=$2 t
    [ -z "$in" ] && return 1
    case $in in
        '~')   t=$HOME ;;
        '~/'*) t=$HOME/${in#\~/} ;;
        *)     t=$in ;;
    esac
    case $t in /*) ;; *) t=$base/$t ;; esac
    _EX_ABS=$( cd -P -- "$t" 2>/dev/null && pwd ) || { _EX_ABS=''; return 1; }
    return 0
}

_ex_check_name() {
    case $1 in
        '')   _EX_MSG="✘ 이름을 입력하세요."; return 1 ;;
        */*)  _EX_MSG="✘ 이름에 / 를 쓸 수 없습니다."; return 1 ;;
        .|..) _EX_MSG="✘ '$1' 은(는) 사용할 수 없습니다."; return 1 ;;
        -*)   _EX_MSG="✘ - 로 시작하는 이름은 사용할 수 없습니다."; return 1 ;;
    esac
    return 0
}

# stat 한 번 → _EX_SIZE / _EX_MTIME
_ex_stat() {
    local p=$1 out sz mt
    _EX_SIZE='-'; _EX_MTIME='-'
    out=$(stat -c '%s|%y' -- "$p" 2>/dev/null) || return 0
    sz=${out%%|*}; mt=${out#*|}
    _hsize "$sz"; _EX_SIZE=$REPLY
    _EX_MTIME="${mt:5:5} ${mt:11:5}"
}

_ex_find() { find "$@" 2>/dev/null; }

# 목록 수집 : find 1회(NUL) → 배열 저장 → "안전한 정렬키<TAB>인덱스"만 sort
#   파일명은 sort 에 절대 안 보낸다. 개행/탭 든 이름도 그대로 보존되고,
#   sort -z 미지원 구형 시스템 tr 의존도 사라진다.
#   정렬키 = 이름(개행/탭을 \n \t 로 치환) 또는 수치(mtime/size, 소수부 제거)
_ex_collect() {
    local line key keyfmt nm t md idx sortflags='' sortdata=''
    local -a hx=() rk=() rt=() rm=() rn=() order=()
    local -a ditems=() dtypes=() dmodes=() fitems=() ftypes=() fmodes=()

    [ "$_EX_HIDDEN" = 1 ] || hx=( ! -name '.*' )
    case $_EX_TAB in
        2) keyfmt='%T@ %y %M %f'; sortflags='-rn' ;;
        3) keyfmt='%s %y %M %f';  sortflags='-rn' ;;
        *) keyfmt='x %y %M %f';   sortflags='-d'  ;;
    esac

    : > "$_EX_TMP" 2>/dev/null
    _ex_find "$_EX_CWD" -mindepth 1 -maxdepth 1 "${hx[@]}" -printf "$keyfmt\0" > "$_EX_TMP"

    while IFS= read -r -d '' line; do
        key=${line%% *}; nm=${line#* }
        t=${nm%% *}; nm=${nm#* }
        md=${nm%% *}; nm=${nm#* }
        rk+=( "$key" ); rt+=( "$t" ); rm+=( "$md" ); rn+=( "$nm" )
        idx=$(( ${#rn[@]} - 1 ))
        case $_EX_TAB in
            2|3) key=${key%%.*} ;;
            *)   _ex_safe_name "$nm"; key=$REPLY ;;
        esac
        sortdata+="$key"$'\t'"$idx"$'\n'
    done < "$_EX_TMP"

    : > "$_EX_SORT_TMP" 2>/dev/null
    printf '%s' "$sortdata" > "$_EX_SORT_TMP"
    sort $sortflags "$_EX_SORT_TMP" > "$_EX_TMP" 2>/dev/null
    while IFS=$'\t' read -r key idx; do
        case $idx in ''|*[!0-9]*) continue ;; esac
        order+=( "$idx" )
    done < "$_EX_TMP"

    for idx in "${order[@]}"; do
        t=${rt[idx]}; nm=${rn[idx]}
        if [ "$t" = d ]; then
            ditems+=( "$nm/" ); dtypes+=( "$t" ); dmodes+=( "${rm[idx]}" )
        else
            fitems+=( "$nm" ); ftypes+=( "$t" ); fmodes+=( "${rm[idx]}" )
        fi
    done

    _EX_ITEMS=( "../" "${ditems[@]}" "${fitems[@]}" )
    _EX_TYPES=( d  "${dtypes[@]}"  "${ftypes[@]}"  )
    _EX_MODES=( d  "${dmodes[@]}"  "${fmodes[@]}"  )
    _EX_NDIR=${#ditems[@]}
    _EX_NFILE=${#fitems[@]}
}

_ex_calc_pages() {
    local n=${#_EX_ITEMS[@]}
    _EX_PAGES=$(( n / _TUI_LIST_MAX + 1 ))
    [ "$_EX_PAGES" -lt 1 ] && _EX_PAGES=1
    [ "$_EX_CUR" -ge "$n" ] && _EX_CUR=$(( n > 0 ? n - 1 : 0 ))
    [ "$_EX_CUR" -lt 0 ] && _EX_CUR=0
    _ex_ensure_visible
}

_ex_ensure_visible() {
    [ "$_EX_CUR" -lt "$_EX_TOP" ] && _EX_TOP=$_EX_CUR
    [ "$_EX_CUR" -ge $((_EX_TOP + _TUI_LIST_MAX)) ] && _EX_TOP=$((_EX_CUR - _TUI_LIST_MAX + 1))
    [ "$_EX_TOP" -lt 0 ] && _EX_TOP=0
}

_ex_refresh() {
    _ex_collect; _ex_calc_pages
    _dirty=1
}

# 선택 해석 → _EX_SEL_PATH / _EX_SEL_KIND (cancel|parent|d|f|l|…)
_ex_resolve() {
    local n=${#_EX_ITEMS[@]} i=$_EX_CUR nm
    _EX_SEL_PATH=''; _EX_SEL_KIND=''
    if [ "$i" -ge "$n" ]; then _EX_SEL_KIND=cancel; return 1; fi
    if [ "$i" -eq 0 ]; then _EX_SEL_KIND=parent; return 2; fi
    nm=${_EX_ITEMS[i]}; _EX_SEL_KIND=${_EX_TYPES[i]}
    [ "$nm" = "*/" ] && nm=${nm%/}
    _ex_join "$_EX_CWD" "$nm"; _EX_SEL_PATH=$REPLY
    return 0
}

_ex_sel_is_target() {
    _ex_resolve
    case $_EX_SEL_KIND in cancel|parent|'') return 1 ;; esac
    return 0
}

# ═══════════════════════════════════════════════════════════════════════
#  렌더 (go.sh 스튜디오와 동일한 헤더 / 탭 / 구분선 / [key] 범례 / 메시지)
# ═══════════════════════════════════════════════════════════════════════

_ex_row_text() {
    local i=$1 nm t md c
    if [ "$i" -eq 0 ]; then
        nm='../'; t=d; md='drwxr-xr-x'; c=$_TUI_INFO
    else
        nm=${_EX_ITEMS[i]}; t=${_EX_TYPES[i]}; md=${_EX_MODES[i]}
        [ "$t" = l ] && nm="$nm@"
        if   [ "$t" = d ]; then c=$_TUI_INFO
        elif [ "$t" = l ]; then c=$_TUI_MAG
        elif [ "$t" = f ]; then case $md in *x*) c=$_TUI_OK ;; *) c='' ;; esac
        else c=$_TUI_DIM
        fi
    fi
    _ex_safe_name "$nm"
    _tui_fit "$REPLY" "$_EX_NAME_W"
    _EX_FIT_NAME=$_TUI_FIT_OUT

    if [ "$t" = d ]; then
        _EX_SIZE='-'; _EX_MTIME='-'
    else
        _ex_stat "$_EX_SEL_PATH" 2>/dev/null
        # _ex_stat 이 실패하면 이전 값이 남지 않도록 초기화
        [ -z "$_EX_SIZE" ] && _EX_SIZE='-'
    fi
    _EX_ROW_COLOR=$c
    _EX_ROW=$(printf '%-4s %-10s %s %8s  %-11s' "$((i+1))." "$md" "$_EX_FIT_NAME" "$_EX_SIZE" "$_EX_MTIME")
}

#  목록 1줄 그리기 (선택 행은 _TUI_SEL_BG 반전)
_ex_render_row() {
    local i=$1 hi=$2 nm t
    # i번째 행의 절대경로를 직접 만들어 stat 에 쓴다 (_EX_CUR 과 무관)
    nm=${_EX_ITEMS[i]}; t=${_EX_TYPES[i]}
    [ "$nm" = "*/" ] && nm=${nm%/}
    _ex_join "$_EX_CWD" "$nm"
    _EX_SEL_PATH=$REPLY
    _ex_row_text "$i"
    if [ "$hi" = 1 ]; then
        _tui_p "${_TUI_SEL_BG}%s${_TUI_RST}\033[K" "$_EX_ROW"
    else
        if [ -n "$_EX_ROW_COLOR" ]; then
            _tui_p "${_EX_ROW_COLOR}%s${_TUI_RST}\033[K" "$_EX_ROW"
        else
            _tui_p "%s\033[K" "$_EX_ROW"
        fi
    fi
}

_ex_render_list() {
    local r vi
    _tui_p "${_TUI_COL_HDR}   %-10s %s %8s  %s${_TUI_RST}\033[K\n" "MODE" "NAME" "SIZE" "MTIME"
    _EX_LINES=1
    r=0
    while [ "$r" -lt "$_TUI_LIST_MAX" ]; do
        vi=$((_EX_TOP + r))
        if [ "$vi" -lt ${#_EX_ITEMS[@]} ]; then
            _ex_render_row "$vi" "$([ "$vi" = "$_EX_CUR" ] && echo 1 || echo 0)"
            printf '\n'
        else
            printf '\033[K\n'
        fi
        _EX_LINES=$((_EX_LINES + 1))
        r=$((r + 1))
    done
}

_ex_render_action() {
    local p kind tgt
    _ex_resolve
    kind=$_EX_SEL_KIND; p=$_EX_SEL_PATH
    if [ "$kind" = cancel ] || [ "$kind" = parent ] || [ -z "$p" ]; then
        _tui_p "  ${_TUI_WARN}선택된 항목이 없습니다. 1-3 탭에서 항목을 고르세요.${_TUI_RST}\033[K\n"
        _EX_LINES=1
        return
    fi
    _ex_safe_name "$p"; _tui_fit "$REPLY" $((_TUI_COLS - 14))
    _tui_p "  ${_TUI_COL_HDR}대상${_TUI_RST} : %s\033[K\n" "$_TUI_FIT_OUT"
    if [ -L "$p" ]; then
        _ex_safe_name "$(readlink -- "$p" 2>/dev/null)"
        _tui_p "  ${_TUI_MAG}링크${_TUI_RST} → %s\033[K\n" "$_TUI_FIT_OUT"
    elif [ -d "$p" ]; then
        _tui_p "  ${_TUI_INFO}폴더${_TUI_RST} : 하위 %s 항목\033[K\n" "$(find "$p" -mindepth 1 2>/dev/null | wc -l)"
    else
        _ex_stat "$p"
        _tui_p "  ${_TUI_DIM}파일${_TUI_RST} : %s · %s\033[K\n" "$_EX_SIZE" "$_EX_MTIME"
    fi
    _tui_p "\033[K\n"
    _tui_p "  ${_TUI_KEY}[c]${_TUI_RST}복사   ${_TUI_KEY}[m]${_TUI_RST}이동   ${_TUI_KEY}[d]${_TUI_RST}삭제   ${_TUI_KEY}[r]${_TUI_RST}이름변경   ${_TUI_KEY}[i]${_TUI_RST}정보\033[K\n"
    if [ -f "$p" ] || [ -L "$p" ]; then
        _tui_p "  ${_TUI_KEY}[e]${_TUI_RST}vi편집   ${_TUI_KEY}[n]${_TUI_RST}nano   ${_TUI_KEY}[v]${_TUI_RST}less보기"
        command -v batcat >/dev/null 2>&1 && _tui_p "   ${_TUI_KEY}[b]${_TUI_RST}batcat보기"
        _tui_p "\033[K\n"
    fi
    _tui_p "  ${_TUI_KEY}[f]${_TUI_RST}하위검색   ${_TUI_KEY}[p]${_TUI_RST}경로복사   ${_TUI_KEY}[1-3/Tab]${_TUI_RST}목록으로\033[K\n"
    _EX_LINES=6
}

_ex_render_footer() {
    case $_EX_TAB in
        1|2|3)
            _tui_p "${_TUI_KEY}[↑↓/j/k]${_TUI_RST}이동 ${_TUI_KEY}[PgUp/PgDn/←→]${_TUI_RST}페이지 ${_TUI_KEY}[Enter]${_TUI_RST}들어가기/작업 ${_TUI_KEY}[s]${_TUI_RST}작업 ${_TUI_KEY}[d]${_TUI_RST}삭제 ${_TUI_KEY}[Tab/1-3]${_TUI_RST}정렬 ${_TUI_KEY}[H]${_TUI_RST}숨김 ${_TUI_KEY}[D/t]${_TUI_RST}폴더/파일 ${_TUI_KEY}[/]${_TUI_RST}검색 ${_TUI_KEY}[?]${_TUI_RST}도움말 ${_TUI_KEY}[q]${_TUI_RST}종료\033[K\n" ;;
        4)
            _tui_p "${_TUI_KEY}[c]${_TUI_RST}복사 ${_TUI_KEY}[m]${_TUI_RST}이동 ${_TUI_KEY}[d]${_TUI_RST}삭제 ${_TUI_KEY}[r]${_TUI_RST}이름변경 ${_TUI_KEY}[i]${_TUI_RST}정보 ${_TUI_KEY}[e/n/v/b]${_TUI_RST}편집·보기 ${_TUI_KEY}[f]${_TUI_RST}하위검색 ${_TUI_KEY}[p]${_TUI_RST}경로복사 ${_TUI_KEY}[1-3/Tab]${_TUI_RST}목록 ${_TUI_KEY}[q/ESC]${_TUI_RST}종료\033[K\n" ;;
    esac
}

_ex_render_full() {
    local _page=1
    [ "$_TUI_LIST_MAX" -gt 0 ] && _page=$((_EX_TOP / _TUI_LIST_MAX + 1))
    _tui_fit "$_EX_CWD" 40
    printf '\033[H'
    _tui_p "${_TUI_HDR_ACC} ◈ 파일 탐색기 Studio [exms] ${_TUI_HDR_BG} %s ${_TUI_HDR_DIM}%s · %d/%d 페이지 · 폴더 %d · 파일 %d · 숨김 %s${_TUI_RST}\033[K\n" \
        "$_TUI_HOST" "$_TUI_FIT_OUT" "$_page" "$_EX_PAGES" "$_EX_NDIR" "$_EX_NFILE" "$([ "$_EX_HIDDEN" = 1 ] && echo ON || echo OFF)"
    _tui_render_tabs "$_EX_TAB" "이름순" "시간순" "크기순" "선택작업"
    _tui_p "${_TUI_DIV}%s${_TUI_RST}\033[K\n" "$_TUI_DIV_LINE"
    if [ "$_EX_TAB" -eq 4 ]; then _ex_render_action; else _ex_render_list; fi
    while [ "$_EX_LINES" -lt "$_TUI_LIST_MAX" ]; do
        printf '\033[K\n'
        _EX_LINES=$((_EX_LINES + 1))
    done
    _tui_p "${_TUI_DIV}%s${_TUI_RST}\033[K\n" "$_TUI_DIV_LINE"
    _ex_render_footer
    _tui_p "${_TUI_MSG}%s${_TUI_RST}\033[K" "$_EX_MSG"
}

_ex_render_delta() {
    local _old=$1 _new=$2 _row
    [ "$_EX_TAB" -eq 4 ] && return 0
    if [ "$_old" -ge "$_EX_TOP" ] && [ "$_old" -lt $((_EX_TOP + _TUI_LIST_MAX)) ]; then
        _row=$((5 + _old - _EX_TOP))
        printf '\033[%d;1H' "$_row"; _ex_render_row "$_old" 0
    fi
    if [ "$_new" -ge "$_EX_TOP" ] && [ "$_new" -lt $((_EX_TOP + _TUI_LIST_MAX)) ]; then
        _row=$((5 + _new - _EX_TOP))
        printf '\033[%d;1H' "$_row"; _ex_render_row "$_new" 1
    fi
}

_ex_help() {
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 파일 탐색기 Studio [exms] 도움말 \033[K${_TUI_RST}\n\n"
    _tui_p "  ${_TUI_KEY}[공통]${_TUI_RST}  1-4/←→/Tab:탭이동  ↑↓/j/k:이동  PgUp/PgDn:페이지  Home/g·End/G:끝  /:검색  N:다음  r:갱신  ?:도움말  q/ESC:종료\n\n"
    _tui_p "  ${_TUI_KEY}[1:이름순]${_TUI_RST}  Enter:폴더들어가기/파일작업  BackSpace:상위  s:작업  d:삭제  c:복사  m:이동  r:이름변경\n"
    _tui_p "  ${_TUI_KEY}[2:시간순]${_TUI_RST}  i:정보  e:vi편집  n:nano  v:less보기  b:batcat보기  f:하위검색  p:경로복사\n"
    _tui_p "  ${_TUI_KEY}[3:크기순]${_TUI_RST}  D:새폴더  t:새파일  R:새로고침  H:숨김토글  o:정렬순환\n"
    _tui_p "  ${_TUI_KEY}[4:선택작업]${_TUI_RST}  선택 항목에 대한 작업 메뉴 (c/m/d/r/i/e/n/v/b/f/p)\n\n"
    _tui_p "  ${_TUI_DIM}표시 규칙${_TUI_RST}: 폴더/ · 링크@ · 실행파일 초록 · 개행/탭은 \\n \\t 로 한 줄 표시 · 긴 이름은 ~ 로 절단\n"
    _tui_p "  ${_TUI_DIM}안전 규칙${_TUI_RST}: 모든 경로 인용+-- · 삭제 전 절대경로 재확인 · 같은 폴더/하위로 이동 차단\n"
    _tui_pause; _tui_enter
}

# ═══════════════════════════════════════════════════════════════════════
#  액션 (go.sh 스튜디오 규약: _tui_leave → 작업 → _tui_pause → _tui_enter)
# ═══════════════════════════════════════════════════════════════════════

_ex_copy_move() {
    local src=$1 mode=$2 label dst target base cnt rc _bad=0
    if [ "$mode" = copy ]; then label='복사'; else label='이동'; fi
    base=${src##*/}
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ %s \033[K${_TUI_RST}\n\n" "$label"
    if [ -z "$base" ] || [ "$src" = / ]; then
        _tui_p "${_TUI_ERR}⛔ 루트(/) 는 %s 할 수 없습니다.${_TUI_RST}\n" "$label"; _tui_pause; _tui_enter; return 1
    fi
    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        _tui_p "${_TUI_ERR}⛔ 대상이 이미 없습니다: %s${_TUI_RST}\n" "$src"; _tui_pause; _tui_enter; return 1
    fi
    while :; do
        _tui_p "  원본       : %s\n  현재 폴더  : %s\n" "$src" "$_EX_CWD"
        _tui_p "  ${_TUI_DIM}(Enter=현재 폴더 · ../ 또는 ../이름 · /절대경로 · ~/경로)${_TUI_RST}\n"
        printf '  목적지 > '
        IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
        [ -z "$_ANSWER" ] && _ANSWER=$_EX_CWD
        if ! _ex_abs "$_ANSWER" "$_EX_CWD"; then
            _tui_p "${_TUI_ERR}⛔ 폴더를 찾을 수 없습니다: %s${_TUI_RST}\n" "$_ANSWER"; continue
        fi
        dst=$_EX_ABS
        [ -d "$dst" ] || { _tui_p "${_TUI_ERR}⛔ 디렉터리가 아닙니다: %s${_TUI_RST}\n" "$dst"; continue; }
        [ -w "$dst" ] || { _tui_p "${_TUI_ERR}⛔ 쓰기 권한이 없습니다: %s${_TUI_RST}\n" "$dst"; continue; }
        break
    done

    [ "$dst" = "$src" ] && _bad=1
    case "$dst/" in "$src/"*) _bad=1 ;; esac
    if [ "$_bad" = 1 ]; then
        _tui_p "${_TUI_WARN}⚠ 원본과 목적지가 같거나 목적지가 원본 안입니다. 작업하지 않습니다.${_TUI_RST}\n"
        _tui_pause; _tui_enter; return 1
    fi
    _ex_join "$dst" "$base"; target=$REPLY
    # 같은 폴더로 복사하면 target == src : 덮어쓰기 분기에서 원본을 지우므로 먼저 차단
    if [ "$target" = "$src" ]; then
        _tui_p "${_TUI_WARN}⚠ 목적지가 원본과 같습니다. 작업하지 않습니다.${_TUI_RST}\n"
        _tui_pause; _tui_enter; return 1
    fi
    if [ -e "$target" ] || [ -L "$target" ]; then
        if ! _tui_confirm "이미 있습니다. 덮어쓸까요? → $target"; then
            _tui_p "${_TUI_WARN}⚠ 건너뜀: %s${_TUI_RST}\n" "$target"; _tui_pause; _tui_enter; return 1
        fi
        if ! rm -rf -- "$target"; then
            _tui_p "${_TUI_ERR}⛔ 기존 대상을 지우지 못했습니다: %s${_TUI_RST}\n" "$target"; _tui_pause; _tui_enter; return 1
        fi
    fi
    if [ -d "$src" ] && [ ! -L "$src" ]; then
        cnt=$(find "$src" -mindepth 1 2>/dev/null | wc -l)
        _tui_p "  폴더 안 항목 %s 개\n" "$cnt"
    fi
    _tui_p "  %s  →  %s\n" "$src" "$target"
    if [ "$mode" = copy ]; then cp -a -- "$src" "$target"; else mv -- "$src" "$target"; fi
    rc=$?
    if [ $rc -eq 0 ]; then _EX_MSG="✔ $label 완료 → $target"; else _EX_MSG="✘ $label 실패 (코드 $rc)"; fi
    _tui_pause; _tui_enter
    return $rc
}

_ex_delete() {
    local t=$1 sz
    _tui_leave
    if [ -z "$t" ] || [ "$t" = / ] || [ "$t" = "$_EX_CWD" ]; then
        _tui_p "${_TUI_ERR}⛔ 삭제할 수 없는 대상입니다: %s${_TUI_RST}\n" "${t:-<빈 경로>}"; _tui_pause; _tui_enter; return 1
    fi
    if [ ! -e "$t" ] && [ ! -L "$t" ]; then
        _tui_p "${_TUI_WARN}⚠ 이미 없습니다: %s${_TUI_RST}\n" "$t"; _tui_pause; _tui_enter; return 1
    fi
    _tui_p "${_TUI_ERR} ━━━━━━━━━━━━ ⚠ 삭제 확인 ━━━━━━━━━━━━ ${_TUI_RST}\n"
    _tui_p "  대상 : ${_TUI_COL_HDR}%s${_TUI_RST}\n" "$t"
    if [ -L "$t" ]; then
        _tui_p "  종류 : 심볼릭 링크 → %s\n" "$(readlink -- "$t" 2>/dev/null)"
        _tui_p "         ${_TUI_DIM}(대상 파일은 지워지지 않습니다)${_TUI_RST}\n"
    elif [ -d "$t" ]; then
        _tui_p "  종류 : 폴더 — 안의 모든 항목까지 삭제\n"
        _tui_p "  항목 : %s 개\n" "$(find "$t" -mindepth 1 2>/dev/null | wc -l)"
    else
        _ex_stat "$t"; sz=$_EX_SIZE
        _tui_p "  종류 : 파일 · %s\n" "$sz"
    fi
    _tui_p "  ${_TUI_ERR}이 작업은 되돌릴 수 없습니다${_TUI_RST}\n"
    if ! _tui_confirm "정말 삭제할까요?"; then
        _tui_p "${_TUI_WARN}⚠ 삭제를 취소했습니다.${_TUI_RST}\n"; _tui_pause; _tui_enter; return 1
    fi
    if rm -rf -- "$t"; then _EX_MSG="✔ 삭제 완료: $t"; rc=0
    else _EX_MSG="✘ 삭제 실패: $t"; rc=1; fi
    _tui_pause; _tui_enter
    return $rc
}

_ex_rename() {
    local t=$1 dir base nn
    dir=${t%/*}; [ -z "$dir" ] && dir=/
    base=${t##*/}
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 이름 변경 \033[K${_TUI_RST}\n\n"
    _tui_p "  현재 이름 : %s\n" "$base"
    _tui_p "  ${_TUI_DIM}(한글·공백·기호 가능. / 는 불가)${_TUI_RST}\n"
    printf '  새 이름 > '
    IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
    nn=$_ANSWER
    if ! _ex_check_name "$nn" || [ "$nn" = "$base" ]; then
        [ "$nn" = "$base" ] && _EX_MSG="✘ 이름이 같습니다."
        _tui_p "${_TUI_ERR}%s${_TUI_RST}\n" "$_EX_MSG"; _tui_pause; _tui_enter; return 1
    fi
    _ex_join "$dir" "$nn"
    if [ -e "$REPLY" ] || [ -L "$REPLY" ]; then
        _tui_p "${_TUI_ERR}⛔ 같은 이름이 이미 있습니다: %s${_TUI_RST}\n" "$nn"; _tui_pause; _tui_enter; return 1
    fi
    if mv -- "$t" "$REPLY" 2>/dev/null; then _EX_MSG="✔ 이름 변경 완료: $nn"; rc=0
    else _EX_MSG="✘ 이름 변경 실패 (권한 없음?)"; rc=1; fi
    _tui_pause; _tui_enter
    return $rc
}

_ex_mkdir() {
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 새 폴더 만들기 \033[K${_TUI_RST}\n\n"
    _tui_p "  위치 : %s\n" "$_EX_CWD"
    printf '  새 폴더 이름 > '
    IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
    if ! _ex_check_name "$_ANSWER"; then
        _tui_p "${_TUI_ERR}%s${_TUI_RST}\n" "$_EX_MSG"; _tui_pause; _tui_enter; return 1
    fi
    _ex_join "$_EX_CWD" "$_ANSWER"
    if [ -e "$REPLY" ] || [ -L "$REPLY" ]; then
        _tui_p "${_TUI_ERR}⛔ 이미 있습니다: %s${_TUI_RST}\n" "$_ANSWER"; _tui_pause; _tui_enter; return 1
    fi
    if mkdir -- "$REPLY" 2>/dev/null; then _EX_MSG="✔ 만들었습니다: $_ANSWER"; rc=0
    else _EX_MSG="✘ 만들지 못했습니다 (권한 없음?)"; rc=1; fi
    _tui_pause; _tui_enter
    return $rc
}

_ex_touch() {
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 새 파일 만들기 \033[K${_TUI_RST}\n\n"
    _tui_p "  위치 : %s\n" "$_EX_CWD"
    printf '  새 파일 이름 > '
    IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
    if ! _ex_check_name "$_ANSWER"; then
        _tui_p "${_TUI_ERR}%s${_TUI_RST}\n" "$_EX_MSG"; _tui_pause; _tui_enter; return 1
    fi
    _ex_join "$_EX_CWD" "$_ANSWER"
    if [ -e "$REPLY" ] || [ -L "$REPLY" ]; then
        _tui_p "${_TUI_ERR}⛔ 이미 있습니다: %s${_TUI_RST}\n" "$_ANSWER"; _tui_pause; _tui_enter; return 1
    fi
    if : > "$REPLY" 2>/dev/null; then _EX_MSG="✔ 만들었습니다: $_ANSWER"; rc=0
    else _EX_MSG="✘ 만들지 못했습니다 (권한 없음?)"; rc=1; fi
    _tui_pause; _tui_enter
    return $rc
}

_ex_info() {
    local t=$1
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 항목 정보 \033[K${_TUI_RST}\n\n"
    ls -ldh -- "$t" 2>/dev/null
    if [ -L "$t" ]; then
        _tui_p "  링크 대상 : %s\n" "$(readlink -- "$t" 2>/dev/null)"
        _tui_p "  실제 대상 : %s\n" "$(readlink -f -- "$t" 2>/dev/null || echo '없음 (끊어진 링크)')"
    fi
    if command -v file >/dev/null 2>&1; then
        _tui_p "  형식     : %s\n" "$(file -b -- "$t" 2>/dev/null)"
    fi
    if [ -d "$t" ] && [ ! -L "$t" ]; then
        _tui_p "  폴더 크기 : %s\n" "$(du -sh -- "$t" 2>/dev/null | cut -f1)"
        _tui_p "  항목 수   : %s 개 (하위 포함)\n" "$(find "$t" -mindepth 1 2>/dev/null | wc -l)"
    elif [ -f "$t" ]; then
        _tui_p "  줄 수     : %s 줄\n" "$(wc -l < "$t" 2>/dev/null)"
    fi
    _tui_pause; _tui_enter
}

_ex_edit() {
    local t=$1 ed=$2
    if [ -d "$t" ] && [ ! -L "$t" ]; then _EX_MSG="✘ 폴더는 편집할 수 없습니다."; return 1; fi
    if [ ! -e "$t" ]; then _EX_MSG="✘ 파일이 없습니다: $t"; return 1; fi
    if ! command -v "$ed" >/dev/null 2>&1; then _EX_MSG="✘ $ed 가 설치되어 있지 않습니다."; return 1; fi
    _tui_leave
    "$ed" "$t" </dev/tty
    _tui_enter
    return 0
}

_ex_view() {
    local t=$1
    if [ -d "$t" ] && [ ! -L "$t" ]; then _EX_MSG="✘ 폴더는 볼 수 없습니다."; return 1; fi
    if [ ! -e "$t" ]; then _EX_MSG="✘ 파일이 없습니다: $t"; return 1; fi
    _tui_leave
    if command -v batcat >/dev/null 2>&1; then
        batcat -- "$t" 2>/dev/null | less -R </dev/tty
    else
        cat -- "$t" 2>/dev/null | less -R </dev/tty
    fi
    _tui_enter
    return 0
}

_ex_find_below() {
    local root=$1 pat found=0 f
    if [ -z "$root" ] || [ ! -d "$root" ]; then _EX_MSG="✘ 폴더가 아닙니다."; return 1; fi
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 하위 검색   대상: %s \033[K${_TUI_RST}\n\n" "$root"
    printf '  검색어 > '
    IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
    [ -z "$_ANSWER" ] && { _tui_p "${_TUI_WARN}⚠ 검색어가 비었습니다.${_TUI_RST}\n"; _tui_pause; _tui_enter; return 1; }
    pat=$_ANSWER
    while IFS= read -r -d '' f; do
        _ex_safe_name "${f#$root/}"; _tui_fit "$REPLY" $((_TUI_COLS - 12))
        _tui_p "  ${_TUI_DIM}%s${_TUI_RST}\n" "$_TUI_FIT_OUT"
        found=$((found + 1))
        if [ "$found" -ge 300 ]; then
            _tui_p "  ${_TUI_DIM}… 300개 초과로 중단${_TUI_RST}\n"; break
        fi
    done < <(find "$root" -name "*$pat*" -print0 2>/dev/null)
    [ "$found" -eq 0 ] && _tui_p "  결과 없음\n"
    _tui_p "  총 %s 건\n" "$found"
    _EX_MSG="✔ 하위 검색 완료: $pat ($found 건)"
    _tui_pause; _tui_enter
    return 0
}

_ex_copy_path() {
    local t=$1
    if command -v xclip >/dev/null 2>&1; then
        printf '%s' "$t" | xclip -selection clipboard 2>/dev/null && { _EX_MSG="✔ 클립보드에 복사했습니다."; return 0; }
    elif command -v xsel >/dev/null 2>&1; then
        printf '%s' "$t" | xsel -b 2>/dev/null && { _EX_MSG="✔ 클립보드에 복사했습니다."; return 0; }
    fi
    _tui_leave
    _ex_safe_name "$t"; _tui_fit "$REPLY" $((_TUI_COLS - 12))
    _tui_p "  ${_TUI_DIM}%s${_TUI_RST}\n" "$_TUI_FIT_OUT"
    _tui_pause; _tui_enter
    return 0
}

_ex_select_to() {
    _EX_CUR=$1
    _EX_TOP=$((_EX_CUR - _EX_CUR % _TUI_LIST_MAX))
    _ex_ensure_visible
}

_ex_jump() {
    local pat=$1 i n=${#_EX_ITEMS[@]}
    for (( i=_EX_CUR; i<n; i++ )); do
        case ${_EX_ITEMS[i]} in *"$pat"*) _ex_select_to "$i"; return 0 ;; esac
    done
    for (( i=0; i<_EX_CUR && i<n; i++ )); do
        case ${_EX_ITEMS[i]} in *"$pat"*) _ex_select_to "$i"; return 0 ;; esac
    done
    return 1
}

_ex_search() {
    _tui_leave
    _tui_p "${_TUI_HDR_ACC} ◈ 이름 검색   (현재 선택 다음부터 한 바퀴) \033[K${_TUI_RST}\n\n"
    printf '  검색어 > '
    IFS= read -r _ANSWER </dev/tty || { _tui_enter; return 1; }
    _tui_enter
    [ -z "$_ANSWER" ] && return 1
    _EX_LASTPAT=$_ANSWER
    if _ex_jump "$_EX_LASTPAT"; then _EX_MSG="✔ 찾았습니다: ${_EX_ITEMS[_EX_CUR]}"
    else _EX_MSG="✘ '$_EX_LASTPAT' 과(와) 일치하는 항목이 없습니다."; fi
    return 0
}

_ex_search_next() {
    if [ -z "${_EX_LASTPAT:-}" ]; then _EX_MSG="✘ 먼저 / 로 검색어를 입력하세요."; return 1; fi
    _EX_CUR=$((_EX_CUR + 1))
    [ "$_EX_CUR" -ge ${#_EX_ITEMS[@]} ] && _EX_CUR=0
    if _ex_jump "$_EX_LASTPAT"; then _EX_MSG="✔ 찾았습니다: ${_EX_ITEMS[_EX_CUR]}"
    else _EX_MSG="✘ '$_EX_LASTPAT' 더 이상 없습니다."; fi
    return 0
}

# 상위 폴더 (경로 스택 우선)
_ex_go_up() {
    [ "$_EX_CWD" = / ] && return 0
    if [ ${#_EX_STACK[@]} -gt 0 ]; then
        local k=$(( ${#_EX_STACK[@]} - 1 ))
        _EX_CWD=${_EX_STACK[k]}; _EX_CUR=${_EX_STACK_CUR[k]}; _EX_TOP=${_EX_STACK_TOP[k]}; _EX_TAB=${_EX_STACK_TAB[k]}
        _EX_STACK=("${_EX_STACK[@]:0:k}")
        _EX_STACK_CUR=("${_EX_STACK_CUR[@]:0:k}")
        _EX_STACK_TOP=("${_EX_STACK_TOP[@]:0:k}")
        _EX_STACK_TAB=("${_EX_STACK_TAB[@]:0:k}")
    else
        _EX_CWD=${_EX_CWD%/*}; [ -z "$_EX_CWD" ] && _EX_CWD=/
        _EX_CUR=0; _EX_TOP=0
    fi
    _ex_refresh
}

_ex_switch_tab() {
    local t=$1
    [ "$t" = "$_EX_TAB" ] && return 0
    _EX_TAB=$t
    _ex_refresh
    case $_EX_TAB in
        1) _EX_MSG="✔ 정렬: 이름순" ;;
        2) _EX_MSG="✔ 정렬: 시간순(최신순)" ;;
        3) _EX_MSG="✔ 정렬: 크기순(큰 것부터)" ;;
        4) _EX_MSG="✔ 선택작업 탭 — c/m/d/r/i/e/n/v/b/f/p" ;;
    esac
}

_ex_layout() {
    _TUI_LIST_MAX=$((_TUI_ROWS - 8))     # 헤더/탭/구분선/컬럼/푸터/메시지 7줄 + 여백
    [ "$_TUI_LIST_MAX" -lt 5 ] && _TUI_LIST_MAX=5
    [ "$_TUI_LIST_MAX" -gt 40 ] && _TUI_LIST_MAX=40
    _EX_NAME_W=$((_TUI_COLS - 40))
    [ "$_EX_NAME_W" -lt 16 ] && _EX_NAME_W=16
}

# ==============================================================================
# 파일 탐색기 스튜디오: exms (Explorer Manager Studio)
# - 4개 탭: [1]이름순 [2]시간순 [3]크기순 [4]선택작업
# - Bash 3.x+ · 무깜빡임 델타 렌더 · go.sh 스튜디오와 동일한 키/색 문법
# ==============================================================================

explorer() {
    local start=${1:-$PWD}
    if ! _ex_abs "$start" "$PWD"; then
        printf '⚠ 경로를 찾을 수 없습니다: %s\n' "$start" >&2
        return 1
    fi
    _EX_CWD=$_ABS
    _EX_TMP="${HOME:-${TMPDIR:-/tmp}}/.exms.$$"
    _EX_SORT_TMP="${_EX_TMP}.sort"
    : > "$_EX_TMP" 2>/dev/null

    _tui_detect_env
    _ex_layout

    _EX_TAB=1; _EX_CUR=0; _EX_TOP=0
    _EX_HIDDEN=0; _EX_LASTPAT=''
    _EX_MSG='✔ 파일 탐색기 준비 완료 ([1-4] 탭, ? 도움말)'
    local -a _EX_STACK=() _EX_STACK_CUR=() _EX_STACK_TOP=() _EX_STACK_TAB=()
    local _dirty=1 _prev_cur=0 _prev_top=0 _prev_tab=0 _old_trap rc
    _old_trap=$(trap -p INT)
    _TUI_ABORT=0
    trap '_TUI_ABORT=1' INT
    trap 'rm -f "$_EX_TMP" "$_EX_SORT_TMP" 2>/dev/null' EXIT

    _tui_enter
    _ex_collect; _ex_calc_pages

    while true; do
        if [ "$_dirty" = 1 ]; then
            _ex_render_full; _dirty=0
        elif [ "$_prev_top" != "$_EX_TOP" ] || [ "$_prev_tab" != "$_EX_TAB" ]; then
            _ex_render_full
        elif [ "$_prev_cur" != "$_EX_CUR" ]; then
            _ex_render_delta "$_prev_cur" "$_EX_CUR"
        fi
        _prev_cur=$_EX_CUR; _prev_top=$_EX_TOP; _prev_tab=$_EX_TAB

        _tui_read_key
        case "$_TUI_K" in
            QUIT|q|Q|0) break ;;
            ESC)
                if [ "$_EX_TAB" -eq 4 ]; then _ex_switch_tab 1
                elif [ -n "$_EX_LASTPAT" ]; then _EX_LASTPAT=''; _EX_MSG='✔ 검색 초기화'; _dirty=1
                else break
                fi ;;
            UP|k)   [ "$_EX_TAB" -ne 4 ] && { [ "$_EX_CUR" -gt 0 ] && _EX_CUR=$((_EX_CUR - 1)); _ex_ensure_visible; } ;;
            DOWN|j) [ "$_EX_TAB" -ne 4 ] && { [ "$_EX_CUR" -lt $((${#_EX_ITEMS[@]} - 1)) ] && _EX_CUR=$((_EX_CUR + 1)); _ex_ensure_visible; } ;;
            PGUP)   [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=$((_EX_CUR - _TUI_LIST_MAX)); [ "$_EX_CUR" -lt 0 ] && _EX_CUR=0; _ex_ensure_visible; } ;;
            PGDN)   [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=$((_EX_CUR + _TUI_LIST_MAX)); [ "$_EX_CUR" -ge ${#_EX_ITEMS[@]} ] && _EX_CUR=$(( ${#_EX_ITEMS[@]} > 0 ? ${#_EX_ITEMS[@]} - 1 : 0 )); _ex_ensure_visible; } ;;
            HOME|g) [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=0; _EX_TOP=0; } ;;
            END|G)  [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=$(( ${#_EX_ITEMS[@]} > 0 ? ${#_EX_ITEMS[@]} - 1 : 0 )); _ex_ensure_visible; } ;;
            LEFT|h)  [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=$((_EX_TOP - _TUI_LIST_MAX)); [ "$_EX_CUR" -lt 0 ] && _EX_CUR=0; _ex_ensure_visible; } ;;
            RIGHT|l) [ "$_EX_TAB" -ne 4 ] && { _EX_CUR=$((_EX_TOP + _TUI_LIST_MAX)); [ "$_EX_CUR" -ge ${#_EX_ITEMS[@]} ] && _EX_CUR=$(( ${#_EX_ITEMS[@]} > 0 ? ${#_EX_ITEMS[@]} - 1 : 0 )); _ex_ensure_visible; } ;;
            TAB) _ex_switch_tab $((_EX_TAB % 4 + 1)) ;;
            1|2|3|4) _ex_switch_tab "$_TUI_K" ;;
            o|O) _ex_switch_tab $((_EX_TAB % 3 + 1)) ;;
            $'\x7f') _ex_go_up; _dirty=1 ;;
            ENTER)
                if [ "$_EX_TAB" -eq 4 ]; then
                    _ex_switch_tab 1
                else
                    _ex_resolve
                    case $_EX_SEL_KIND in
                        cancel) break ;;
                        parent) _ex_go_up; _dirty=1 ;;
                        d)
                            _EX_STACK+=( "$_EX_CWD" ); _EX_STACK_CUR+=( "$_EX_CUR" )
                            _EX_STACK_TOP+=( "$_EX_TOP" ); _EX_STACK_TAB+=( "$_EX_TAB" )
                            _EX_CWD=$_EX_SEL_PATH; _EX_CUR=0; _EX_TOP=0
                            _ex_refresh ;;
                        *) _ex_switch_tab 4 ;;
                    esac
                fi ;;
            s|S) if _ex_sel_is_target; then _ex_switch_tab 4; else _EX_MSG='✘ 상위 폴더/Cancel 는 작업할 수 없습니다.'; fi ;;
            d|DELK) if _ex_sel_is_target; then _ex_delete "$_EX_SEL_PATH"; rc=$?; [ $rc -eq 0 ] && _ex_switch_tab 1; _dirty=1; fi ;;
            c) if _ex_sel_is_target; then _ex_copy_move "$_EX_SEL_PATH" copy; _dirty=1; fi ;;
            m) if _ex_sel_is_target; then _ex_copy_move "$_EX_SEL_PATH" move; [ $? -eq 0 ] && _ex_switch_tab 1; _dirty=1; fi ;;
            r) if _ex_sel_is_target; then _ex_rename "$_EX_SEL_PATH"; [ $? -eq 0 ] && _ex_switch_tab 1; _dirty=1; fi ;;
            i) if _ex_sel_is_target; then _ex_info "$_EX_SEL_PATH"; _dirty=1; fi ;;
            e) if _ex_sel_is_target; then _ex_edit "$_EX_SEL_PATH" vi; _dirty=1; fi ;;
            n) if _ex_sel_is_target; then _ex_edit "$_EX_SEL_PATH" nano; _dirty=1; fi ;;
            v|b) if _ex_sel_is_target; then _ex_view "$_EX_SEL_PATH"; _dirty=1; fi ;;
            f) if _ex_sel_is_target; then _ex_find_below "$_EX_SEL_PATH"; _dirty=1; fi ;;
            p) if _ex_sel_is_target; then _ex_copy_path "$_EX_SEL_PATH"; _dirty=1; fi ;;
            D) _ex_mkdir; _dirty=1 ;;
            t) _ex_touch; _dirty=1 ;;
            R) _tui_detect_env; _ex_layout
               _ex_refresh; _EX_MSG='✔ 새로 고쳤습니다.' ;;
            H) [ "$_EX_HIDDEN" = 1 ] && _EX_HIDDEN=0 || _EX_HIDDEN=1
               _EX_CUR=0; _EX_TOP=0; _ex_refresh
               _EX_MSG="✔ 숨김 파일: $([ "$_EX_HIDDEN" = 1 ] && echo 표시 || echo 감춤)" ;;
            '/') _ex_search; _dirty=1 ;;
            N) _ex_search_next ;;
            \?) _ex_help; _dirty=1 ;;
        esac
    done

    trap - INT EXIT
    [ -n "$_old_trap" ] && eval "$_old_trap"
    rm -f "$_EX_TMP" "$_EX_SORT_TMP" 2>/dev/null
    _tui_leave
    printf '  파일 탐색기를 종료했습니다.\n'
    return 0
}

exp() { explorer "$@"; }

explorer "$@"
