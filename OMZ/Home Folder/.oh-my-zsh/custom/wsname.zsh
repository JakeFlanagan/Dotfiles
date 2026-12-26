# Rename a KineticWE workspace: wsname <number> <name>
wsname() {
  if (( $# < 2 )); then
    echo "Usage: wsname <number> <name>" >&2
    return 1
  fi

  local num=$1 id
  shift
  id=$(awk -F= -v k="Id_$num" '$1==k{print $2; exit}' ~/.config/kineticwe/kineticwe.kwe)

  if [[ -z $id ]]; then
    echo "wsname: no workspace $num" >&2
    return 1
  fi

  busctl --user call org.kde.KWin /VirtualDesktopManager \
    org.kde.KWin.VirtualDesktopManager setDesktopName ss "$id" "$*"
}
