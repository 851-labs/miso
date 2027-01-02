# Shared by b and own-tests.sh. A value can be the name of a package or look like a switch.
test_option_takes_value() {
    case "$1" in
    -k | --tag | --skip-tag | --replay | --engine | --timeout | --seed | --seeds | --fuzz | --trials | \
    --shrink-probes | --slowest | --slot | --db | --color | --self-profile-trace) return 0 ;;
    *) return 1 ;;
    esac
}

# A bare word asks Blood for callers of a function. If it is a package name, show the path instead.
check_test_name() {
    case "$1" in "" | -* | */* | *.* | *" "*) return 0 ;; esac
    wrong=0
    folder=$(echo "$1" | tr _ -)
    for manifest in $(find apps pkg \( -path "*/$1/package.blood" -o -path "*/$folder/package.blood" \)); do
        echo "test: \"$1\" can be any function. For the package: ./b test $(dirname "$manifest")" >&2
        wrong=2
    done
    return "$wrong"
}
