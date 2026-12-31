# Bash completion for the standalone validator.
_alv_complete() {
    local word=${COMP_WORDS[COMP_CWORD]} previous=${COMP_WORDS[COMP_CWORD-1]} choices
    case "$previous" in
        --profile)
            choices='correctness assurance security portability refactoring architecture syntax-preview calls-preview'
            if [[ $word == *,* ]]; then
                local prefix=${word%,*},
                COMPREPLY=( $(compgen -P "$prefix" -W "$choices" -- "${word##*,}") )
                return 0
            fi
            choices="$choices all" ;;
        --format) choices='unix json sexp junit sarif' ;;
        --dialect) choices='strict lax clautolisp autocad-2022 autocad-2026 bricscad-v25 bricscad-v26 bricscad-v27' ;;
        --encoding) choices='utf-8 utf-16le utf-16be cp1252' ;;
        *) case "$word" in
               -*) choices='--generate-config --debug --advanced --infer-dependencies --config --exceptions --profile --format --output --junit --dialect --encoding --global --require-declarations --help --version --' ;;
               *) COMPREPLY=(); return 0 ;;
           esac ;;
    esac
    COMPREPLY=( $(compgen -W "$choices" -- "$word") )
}
complete -o default -F _alv_complete alva
