#!/usr/bin/env bash
# -*- coding: utf-8 -*-
# region header
# [Project page](https://tsickert.com/bashlink)

# Copyright Torben Sickert (info["~at~"]tsickert.com) 16.12.2012

# License
# -------

# This library written by Torben Sickert stands under a creative commons naming
# 4.0 international license.
# See https://creativecommons.org/licenses/by/4.0/deed.de
# endregion
# shellcheck disable=SC2016,SC2034,SC2155
# Expand aliases in non interactive shells.
# NOTE: Has to be applied before the "load once" guard since the shell option
# may have been reset (or never been set) in the current shell although the
# module has been loaded already.
shopt -s expand_aliases
# Ensure to load module "module" once.
(( ${#BL_MODULE_IMPORTED[@]} > 0 )) && \
    return 0
if [ "${BL_MODULE_RETRIEVE_REMOTE_MODULES:-}" = '' ]; then
    declare -g BL_MODULE_RETRIEVE_REMOTE_MODULES=false
fi
declare -g BL_MODULE_KNOWN_REMOTE_URLS=(
    https://unpkg.com/bashlink
    https://cdn.jsdelivr.net/npm/bashlink
)
# region import
alias bl.module.download=bl_module_download
bl_module_download() {
    local -r __documentation__='
        Simply downloads missing modules.

        >>> bl.module.download --silent https://domain.tld/path/to/file.ext; echo $?
        6
    '
    command curl --fail --insecure --location "$@"
    return $?
}

declare -g BL_MODULE_TIDY_UP_PATH=false
if \
    $BL_MODULE_RETRIEVE_REMOTE_MODULES && \
    ! [ -f "$(dirname "${BASH_SOURCE[0]}")/path.sh" ]
then
    for BL_MODULE_URL in "${BL_MODULE_KNOWN_REMOTE_URLS[@]}"; do
        if bl.module.download \
            --show-error \
            --silent \
            "${BL_MODULE_URL}/path.sh" \
                >"$(dirname "${BASH_SOURCE[0]}")/path.sh"
        then
            [ "${BL_MODULE_REMOTE_MODULE_CACHE_PATH:-}" = '' ] && \
                BL_MODULE_TIDY_UP_PATH=true
            break
        fi
    done
fi
# shellcheck source=./path.sh
source "$(dirname "${BASH_SOURCE[0]}")/path.sh"
if \
    $BL_MODULE_RETRIEVE_REMOTE_MODULES && \
    $BL_MODULE_TIDY_UP_PATH && \
    [[ $BL_MODULE_AVOID_TIDY_UP_PATH != true ]];
then
    rm "$(dirname "${BASH_SOURCE[0]}")/path.sh"
fi
# endregion
#  region variables
declare -gr BL_MODULE__DOCUMENTATION__='
    Central module import mechanism. To scope modules and ensure running each
    module only once.
'
declare -gr BL_MODULE_CURRENT_PATH="$(
    dirname "$(readlink -f "${BASH_SOURCE[0]}")"
)/"
declare -gr BL_MODULE_INSTANCE_ID="$(
    echo "$BL_MODULE_CURRENT_PATH" | \
        sed 's:/:-:g' | \
            sed 's/^-//' | \
                sed 's/-$//'
)"
declare -ag BL_MODULE_ALLOWED_NAMES=(
    BASH_REMATCH
    COLUMNS
    HISTFILESIZE
    HISTSIZE
    LINES
)
declare -g BL_MODULE_BASH_VERSION_TEST=''
declare -g BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE=''
declare -g BL_MODULE_DECLARED_NAMES_AFTER_SOURCE=''
declare -ag BL_MODULE_DIRECTORY_NAMES_TO_IGNORE=(
    apiDocumentation
    data
    documentation
    mockup
    node_modules
    test
)
declare -ag BL_MODULE_FILE_NAMES_TO_IGNORE=(
    package.json
    package-lock.json
    PKGBUILD
    readme.md
    yarn.lock
)
declare -ig BL_MODULE_IMPORT_LEVEL=0
# Names introduced by nested imports of the current top level import as lines
# of "<import level> <name>". They belong to the nested modules and not to the
# importing ones on lower levels.
declare -g BL_MODULE_NESTED_DECLARED_NAMES=''
# NOTE: Only needed (and therefore only enabled) during top level imports with
# namespace check to avoid overhead for regular imports.
declare -g BL_MODULE_TRACK_NESTED_DECLARED_NAMES=false
declare -ag BL_MODULE_IMPORTED=(
    "$(bl.path.convert-to-absolute "${BASH_SOURCE[0]}")"
    "$(bl.path.convert-to-absolute "${BASH_SOURCE[1]}")"
    "$(bl.path.convert-to-absolute "$(dirname "${BASH_SOURCE[0]}")/path.sh")"
)
declare -ag BL_MODULE_KNOWN_EXTENSIONS=(
    .sh
    ''
    .zsh
    .csh
    .ksh
    .bash
    .shell
)
declare -g BL_MODULE_TIDY_UP=false
declare -g BL_MODULE_SYNC_BEFORE_RESOLVE=false
if \
    $BL_MODULE_RETRIEVE_REMOTE_MODULES && \
    [[ "${BL_MODULE_REMOTE_MODULE_CACHE_PATH:-}" = '' ]]
then
    declare -g BL_MODULE_REMOTE_MODULE_CACHE_PATH="$(
        mktemp \
            --directory \
            --suffix="-bashlink-module-cache-${USER:-unknown-user}"
    )"
    BL_MODULE_TIDY_UP=true
fi
## region module scope check configurations
declare -g BL_MODULE_PREVENT_NAMESPACE_CHECK=true
declare -g BL_MODULE_COMPLAIN_ABOUT_DIRTY_SCOPE_BEFORE_NAMESPACE_CHECK=true
# NOTE: Modules can append their own rules right after sourcing this file to
# shorten their scope name (applied after the defaults, so "-" is already
# replaced), e.g. for module "module-name":
#     BL_MODULE_FUNCTION_SCOPE_REWRITES+=('^modulename$/mn/')
#     BL_MODULE_GLOBAL_SCOPE_REWRITES+=('^MODULENAME$/MN/')
# They are evaluated after sourcing the module.
declare -ag BL_MODULE_FUNCTION_SCOPE_REWRITES=(
    '^bashlink(([._][a-zA-Z_-]+)+)$/bl\1/'
    '[^a-zA-Z0-9._]/./g'
)
declare -ag BL_MODULE_GLOBAL_SCOPE_REWRITES=(
    '^BASHLINK(([._][a-zA-Z_-]+)+)$/BL\1/'
    '[^a-zA-Z0-9_]/_/g'
)
# NOTE: Additional scope name prefixes accepted in any module (case sensitive):
declare -ag BL_MODULE_ALLOWED_FUNCTION_SCOPE_NAME_PREFIXES=()
declare -ag BL_MODULE_ALLOWED_GLOBAL_SCOPE_NAME_PREFIXES=(BL_GLOBALS)
## endregion
# NOTE: The checksum invalidates cached resolutions whenever the resolving
# logic changes (e.g. after an update). Modification times are not reliable
# since npm normalizes them.
declare -g BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH="/tmp/bashlink-module-name-resolve-cache-${BL_MODULE_INSTANCE_ID}-$(
    cksum <"${BASH_SOURCE[0]}" | cut --delimiter ' ' --fields 1
)-${USER:-unknown-user}"
# NOTE: In-memory copy of the resolving cache file (keyed like the file:
# "reference##second##third") so that resolving an already known reference
# does not need to fork a subshell and "awk" on every import. It is loaded
# once per shell when this module is sourced. Entries other shells append to
# the file later are still found via the file lookup in "bl.module.resolve".
declare -gA BL_MODULE_NAME_RESOLVING_CACHE=()
# NOTE: Result of "bl.module.resolve-cached" (avoids a subshell per call).
declare -g BL_MODULE_RESOLVED=''
# endregion
# region functions
alias bl.module.check-name=bl_module_check_name
bl_module_check_name() {
    local -r __documentation__='
        Checks if given name belongs to given scope. The optional third
        argument selects which allowed scope name prefixes are accepted
        additionally: "function", "global", "none" or both if not set.

        >>> bl.module.check-name "bl_module_check_name" "bl_module"; echo $?
        0

        >>> bl.module.check-name "BL_MODULE_CHECK_NAME" "BL_MODULE"; echo $?
        0

        Scope names are case sensitive:

        >>> bl.module.check-name "BL_MODULE_CHECK_NAME" "bl_module"; echo $?
        1

        >>> bl.module.check-name "bl_module_check_name" "bl_other_module"; echo $?
        1

        >>> bl.module.check-name "bl_other_module_not_existing" "bl_module"; echo $?
        1

        >>> bl.module.check-name "BL_OTHER_MODULE_NOT_EXISTING" "bl_module"; echo $?
        1

        A scope has to be followed by a delimiter:

        >>> bl.module.check-name "bl_modules" "bl_module"; echo $?
        1

        >>> bl.module.check-name "bl_cli_enable_color" "bl.c"; echo $?
        1

        >>> bl.module.check-name "bl_c_enable_color" "bl.c"; echo $?
        0

        Names starting with an allowed function or global scope name prefix
        are accepted as well (case sensitive):

        >>> local BL_MODULE_ALLOWED_FUNCTION_SCOPE_NAME_PREFIXES=(abc)
        >>> local BL_MODULE_ALLOWED_GLOBAL_SCOPE_NAME_PREFIXES=(ABC)
        >>> bl.module.check-name "abc_foo" "bl_module" function; echo $?
        >>> bl.module.check-name "ABC_FOO" "bl_module" function; echo $?
        >>> bl.module.check-name "ABC_FOO" "bl_module" global; echo $?
        >>> bl.module.check-name "abc_foo" "bl_module" global; echo $?
        >>> bl.module.check-name "abc_foo" "bl_module"; echo $?
        >>> bl.module.check-name "abc_foo" "bl_module" none; echo $?
        >>> bl.module.check-name "xyz_foo" "bl_module"; echo $?
        0
        1
        0
        1
        0
        1
        1
    '
    local -r name="$1"
    local -r resolved_scope_name="$2"
    # NOTE: Avoid sub shells here since this function is called for each
    # declared name during namespace checks.
    local -r alternate_resolved_scope_name="${resolved_scope_name//./_}"
    # NOTE: Quoted parts are matched literally.
    if ! [[ \
        "$name" =~ ^"${resolved_scope_name}"([._]|$) || \
        "$name" =~ ^"${alternate_resolved_scope_name}"([._]|$) \
    ]]; then
        local excluded=false
        if [[ "$3" != none ]]; then
            local -a excluded_patterns=()
            if [[ "$3" != global ]]; then
                excluded_patterns+=(
                    "${BL_MODULE_ALLOWED_FUNCTION_SCOPE_NAME_PREFIXES[@]}"
                )
            fi
            if [[ "$3" != function ]]; then
                excluded_patterns+=(
                    "${BL_MODULE_ALLOWED_GLOBAL_SCOPE_NAME_PREFIXES[@]}"
                )
            fi
            local excluded_pattern
            for excluded_pattern in "${excluded_patterns[@]}"; do
                if [[ $name =~ ^${excluded_pattern}[._a-zA-Z]* ]]; then
                    excluded=true
                    break
                fi
            done
            if ! $excluded; then
                for excluded_pattern in "${BL_MODULE_ALLOWED_NAMES[@]}"; do
                    if [[ "$excluded_pattern" = "$name" ]]; then
                        excluded=true
                        break
                    fi
                done
            fi
        fi
        if ! $excluded; then
            return 1
        fi
    fi
}
alias bl.module.determine-aliases=bl_module_determine_aliases
bl_module_determine_aliases() {
    local -r __documentation__='
        Returns all defined aliases in the current scope.

        >>> alias bl_module_test_alias=true
        >>> bl.module.determine-aliases | grep --line-regexp bl_module_test_alias
        >>> bl.module.determine-aliases | grep --line-regexp bl.module.import
        bl_module_test_alias
        bl.module.import
    '
    alias | \
        command grep '^alias' | \
            cut --delimiter ' ' --fields 2 - | \
                cut --delimiter '=' --fields 1
}
alias bl.module.determine-declared-names=bl_module_determine_declared_names
bl_module_determine_declared_names() {
    local -r __documentation__='
        Return all declared variables and function in the current scope.

        ```bash
            declarations="$(bl.module.determine-declared-names)"

            declarations="$(
                bl.module.determine-declared-names --only-functions
            )"
        ```

        >>> bl_module_test_function() { :; }
        >>> declare -g BL_MODULE_TEST_VARIABLE=1
        >>> bl.module.determine-declared-names | \
        >>>     grep --line-regexp bl_module_test_function
        >>> bl.module.determine-declared-names | \
        >>>     grep --line-regexp BL_MODULE_TEST_VARIABLE
        bl_module_test_function
        BL_MODULE_TEST_VARIABLE

        >>> bl_module_test_function() { :; }
        >>> declare -g BL_MODULE_TEST_VARIABLE=1
        >>> bl.module.determine-declared-names --only-functions | \
        >>>     grep --line-regexp bl_module_test_function
        >>> bl.module.determine-declared-names --only-functions | \
        >>>     grep --count --line-regexp BL_MODULE_TEST_VARIABLE
        bl_module_test_function
        0
    '
    local only_functions=false
    if [ "$1" = '--only-functions' ]; then
        only_functions=true
    fi

    {
        declare -F | \
            cut --delimiter ' ' --fields 3
        $only_functions || \
            declare -p | \
                command grep '^declare' | \
                    cut --delimiter ' ' --fields 3 - | \
                        cut --delimiter '=' --fields 1
    } | sort --unique
}
alias bl.module.is-defined=bl_module_is_defined
bl_module_is_defined() {
    local -r __documentation__='
        Tests if variable is defined (can also be empty)

        >>> local foo=bar
        >>> bl.module.is-defined foo; echo $?
        >>> [[ -v foo ]]; echo $?
        0
        0
        >>> local defined_but_empty=""
        >>> bl.module.is-defined defined_but_empty; echo $?
        0
        >>> bl.module.is-defined undefined_variable; echo $?
        1
        >>> set -o nounset
        >>> bl.module.is-defined undefined_variable; echo $?
        1

        # Same Tests for bash < 4.3
        >>> BL_MODULE_BASH_VERSION_TEST=true
        >>> local foo="bar"
        >>> bl.module.is-defined foo; echo $?
        0
        >>> BL_MODULE_BASH_VERSION_TEST=true
        >>> local defined_but_empty=""
        >>> bl.module.is-defined defined_but_empty; echo $?
        0
        >>> BL_MODULE_BASH_VERSION_TEST=true
        >>> bl.module.is-defined undefined_variable; echo $?
        1
        >>> BL_MODULE_BASH_VERSION_TEST=true
        >>> set -o nounset
        >>> bl.module.is-defined undefined_variable; echo $?
        1
    '
    (
        set +o nounset
        if \
            ((
                BASH_VERSINFO[0] > 4 ||
                (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 3)
            )) && \
            [ "$BL_MODULE_BASH_VERSION_TEST" = '' ]
        then
            [[ -v "${1:-}" ]] || \
                exit 1
        else # for bash < 4.3
            # NOTE: ${varname:-foo} expands to foo if varname is unset or set
            # to the empty string; ${varname-foo} only expands to foo if
            # variable name is unset.
            eval \
                '! [[ "${'"$1"'-this_variable_is_undefined_!!!}" == ' \
                '"this_variable_is_undefined_!!!" ]]'
            exit $?
        fi
    )
}
alias bl.module.is-imported=bl_module_is_imported
bl_module_is_imported() {
    local -r __documentation__='
        Checks if giveb module is already imported.

        >>> bl.module.is-imported bashlink.module; echo $?
        0

        >>> bl.module.is-imported bashlink.not_existing; echo $?
        +bl.doctest.contains
        error: Module file path for "bashlink.not_existing" could not be
        1
    '
    local caller_file_path="${BASH_SOURCE[1]}"
    # NOTE: The second parameter is only used for internal performance
    # optimization (avoid to resolve one name twice).
    local file_path
    if (( $# == 3 )); then
        file_path="$2"
    else
        if (( $# == 2 )); then
            caller_file_path="$2"
        fi
        bl_module_resolve_cached "$1" "$caller_file_path"
        file_path="$BL_MODULE_RESOLVED"
    fi
    # Check if module already loaded.
    local loaded_module
    for loaded_module in "${BL_MODULE_IMPORTED[@]}"; do
        if [ "$loaded_module" = "$file_path" ]; then
            return 0
        fi
    done

    return 1
}
alias bl.module.log-plain=bl_module_log_plain
bl_module_log_plain() {
    local -r __documentation__='
        Prints arbitrary strings, no matter which output descriptor is defined.

        >>> bl.module.log-plain test
        test
    '
    if hash bl.logging.plain &>/dev/null; then
        bl.logging.plain "$@"
    else
        echo "$@"
    fi
}
# NOTE: Depends on "bl.module.log-plain"
alias bl.module.log=bl_module_log
bl_module_log() {
    local -r __documentation__='
        Logs arbitrary strings with given level.

        >>> bl.module.log test
        info: test
    '
    if hash bl.logging.log &>/dev/null; then
        bl.logging.log "$@" ||
            return $?
    elif [[ "$2" != '' ]]; then
        local level=$1
        shift
        local exception=false
        if [ "$level" = warn ]; then
            level=warning
        elif [ "$level" = error_exception ]; then
            exception=true
            level=error
        fi
        if [ "$level" = error ]; then
            bl.module.log-plain "${level}:" "$@" \
                1>&2
        else
            bl.module.log-plain "${level}: $*"
        fi
        $exception && \
            return 1
    else
        bl.module.log-plain "info: $*"
    fi
}
# NOTE: Depends on "bl.module.log"
alias bl.module.import-raw=bl_module_import_raw
bl_module_import_raw() {
    local -r __documentation__='
        Imports given module into current scope.

        >>> bl.module.import-raw bashlink.not_existing; echo $?
        +bl.doctest.ellipsis
        ...
        error: Failed to source module "bashlink.not_existing".
        1
    '
    # NOTE: Declare all locals before taking snapshots of declared names.
    local -i return_code=0
    local declared_names_before_source=''
    local track_nested_declared_names=false
    if \
        $BL_MODULE_TRACK_NESTED_DECLARED_NAMES && \
        (( BL_MODULE_IMPORT_LEVEL > 0 ))
    then
        track_nested_declared_names=true
        declared_names_before_source="$(bl.module.determine-declared-names)"
    fi
    BL_MODULE_IMPORT_LEVEL=$((BL_MODULE_IMPORT_LEVEL + 1))
    # shellcheck disable=SC1090
    source "$1"
    return_code=$?
    if \
        $BL_MODULE_TIDY_UP && \
        [[ "$1" == "$BL_MODULE_REMOTE_MODULE_CACHE_PATH"* ]]
    then
        rm "$1"
    fi
    if (( return_code != 0 )); then
        bl.module.log error_exception "Failed to source module \"$1\"." ||
            return $?
    fi
    BL_MODULE_IMPORT_LEVEL=$((BL_MODULE_IMPORT_LEVEL - 1))
    if $track_nested_declared_names; then
        # NOTE: "diff" exits with "1" if differences were found which would
        # fail the pipeline (e.g. with "pipefail" enabled via exception
        # handling). Its status must not leak as this function's return code
        # since a module may end with a nested import.
        BL_MODULE_NESTED_DECLARED_NAMES+="$(
            diff \
                <(echo "$declared_names_before_source") \
                <(bl.module.determine-declared-names) | \
                    command sed \
                        --quiet \
                        "s/^> /${BL_MODULE_IMPORT_LEVEL} /p" || \
                            true
        )"$'\n'
    fi
}
alias bl.module.get-nested-declared-names=bl_module_get_nested_declared_names
bl_module_get_nested_declared_names() {
    local -r __documentation__='
        Prints names introduced by imports nested deeper than current import
        level (see "BL_MODULE_NESTED_DECLARED_NAMES").

        >>> local BL_MODULE_IMPORT_LEVEL=1
        >>> local BL_MODULE_NESTED_DECLARED_NAMES=$'"'"'1 a\n2 b\n3 c\n'"'"'
        >>> bl.module.get-nested-declared-names
        b
        c
    '
    echo "$BL_MODULE_NESTED_DECLARED_NAMES" | \
        command awk -v level="$BL_MODULE_IMPORT_LEVEL" '$1 > level {print $2}'
}
# NOTE: Depends on "bl.module.log"
alias bl.module.import-with-namespace-check=bl_module_import_with_namespace_check
bl_module_import_with_namespace_check() {
    local -r __documentation__='
        Sources a script and checks variable definitions before and after
        sourcing.

        >>> bl.module.import-with-namespace-check test bashlink.module; echo $?
        +bl.doctest.multiline_contains
        warning: Namespace "bl_module" in "bashlink.module" is not clean: Name "
    '
    local -r file_path="$1"
    local -r scope_name="$2"
    # NOTE: Prefixes are determined again after sourcing since the module can
    # add its own scope rewrites.
    local function_scope_name_prefix="$(
        bl.module.rewrite-function-scope-name "$scope_name"
    )"
    local alternate_function_scope_name_prefix="${function_scope_name_prefix//./_}"
    local variable_scope_name_prefix="$(
        bl.module.rewrite-global-scope-name "${scope_name^^}"
    )"
    # NOTE: Each call needs its own snapshots since imports can be nested.
    local -r declared_function_names_before_source_file_path="$(
        mktemp \
            --suffix="-bashlink-module-declared-function-names-before-source-${scope_name}"
    )"
    local -r declared_names_before_source_file_path="$(
        mktemp \
            --suffix="-bashlink-module-declared-names-before-source-${scope_name}"
    )"
    local -r declared_names_after_source_file_path="$(
        mktemp \
            --suffix="-bashlink-module-declared-names-after-source-${scope_name}"
    )"
    if (( BL_MODULE_IMPORT_LEVEL == 0 )); then
        BL_MODULE_NESTED_DECLARED_NAMES=''
        BL_MODULE_TRACK_NESTED_DECLARED_NAMES=true
    fi
    BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE=''
    # NOTE: All unprefixed variables which are declared after
    # "bl.module.determine-declared-names" will be interpreted as newly
    # introduced variables from given module.
    local name
    local new_declared_names
    # region "do not declare any variable" area
    bl.module.determine-declared-names \
        --only-functions \
        >"$declared_function_names_before_source_file_path"
    ## region check if scope is clean before sourcing
    bl.module.determine-declared-names \
        >"$declared_names_before_source_file_path"

    if $BL_MODULE_COMPLAIN_ABOUT_DIRTY_SCOPE_BEFORE_NAMESPACE_CHECK; then
        while read -r name; do
            # NOTE: Exported variables are configurations given via
            # environment (e.g. "BL_GLOBALS_*") and therefore expected.
            if \
                [[ "${!name@a}" != *x* ]] && {
                    bl.module.check-name \
                        "$name" "$function_scope_name_prefix" none || \
                    bl.module.check-name \
                        "$name" "$variable_scope_name_prefix" none
                }
            then
                bl.module.log warn \
                    "Namespace \"${alternate_function_scope_name_prefix}\" in" \
                    "\"${scope_name}\" is not clean: Name \"${name}\" is" \
                    "already defined." \
                    1>&2
            fi
        done < "$declared_names_before_source_file_path"
    fi
    ## endregion
    bl.module.import-raw "$file_path"
    function_scope_name_prefix="$(
        bl.module.rewrite-function-scope-name "$scope_name"
    )"
    alternate_function_scope_name_prefix="${function_scope_name_prefix//./_}"
    variable_scope_name_prefix="$(
        bl.module.rewrite-global-scope-name "${scope_name^^}"
    )"
    if (( BL_MODULE_IMPORT_LEVEL == 0 )); then
        BL_MODULE_TRACK_NESTED_DECLARED_NAMES=false
    fi
    # Check if sourcing has introduced unprefixed names.
    bl.module.determine-declared-names \
        >"$declared_names_after_source_file_path"
    # endregion
    # NOTE: Names of nested imports have been checked by their own import.
    new_declared_names="$(
        ! diff \
            "$declared_names_before_source_file_path" \
            "$declared_names_after_source_file_path" | \
                command grep -e "^>" | \
                    command sed 's/^> //' | \
                        command grep \
                            --fixed-strings \
                            --invert-match \
                            --line-regexp \
                            --file <(bl.module.get-nested-declared-names)
    )"
    for name in $new_declared_names; do
        if \
            ! bl.module.check-name \
                "$name" "$function_scope_name_prefix" function && \
            ! bl.module.check-name "$name" "$variable_scope_name_prefix" global
        then
            bl.module.log \
                warn \
                "Module \"${scope_name}\" introduces a global unprefixed" \
                "name: \"$name\". Maybe it should be prefixed with" \
                "\"${function_scope_name_prefix}\"," \
                "\"${alternate_function_scope_name_prefix}\" or" \
                "\"${variable_scope_name_prefix}\"." \
                1>&2
        fi
    done
    # NOTE: This part is only needed for module introspection features.
    if (( BL_MODULE_IMPORT_LEVEL == 0 )); then
        BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE="$(
            ! diff \
                "$declared_function_names_before_source_file_path" \
                <(bl.module.determine-declared-names --only-functions) | \
                    command grep '^>' | \
                        command sed 's/^> //' | \
                            command grep \
                                --fixed-strings \
                                --invert-match \
                                --line-regexp \
                                --file <(bl.module.get-nested-declared-names)
        )"
    fi
    rm \
        "$declared_function_names_before_source_file_path" \
        "$declared_names_before_source_file_path" \
        "$declared_names_after_source_file_path"
}
# NOTE: Depends on "bl.module.import-raw" and "bl.module.import-with-namespace-check"
alias bl.module.import=bl_module_import
bl_module_import() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Main function to do all checks and module reference resolves to source
        given module.

        NOTE: Do not use `bl.module.import` inside functions -> aliases do not
        work.

        >>> (
        >>>     bl.module.import bashlink.logging
        >>>     bl_logging_set_level warn
        >>>     bl.module.import bashlink.mockup.b
        >>> )
        +bl.doctest.multiline_contains
        imported module c
        introduces a global unprefixed name: "foo123". Maybe it should be
        imported module b

        Variables configured via environment do not dirty the scope of a
        module.

        >>> (
        >>>     export BL_MOCKUP_A_CONFIGURATION=value
        >>>     bl.module.import bashlink.mockup.a
        >>> )
        imported module a

        Modules should be imported only once.

        >>> (
        >>>     bl.module.import bashlink.mockup.a
        >>>     bl.module.import bashlink.mockup.a
        >>> )
        imported module a
        >>> (
        >>>     bl.module.import bashlink.mockup.a
        >>>     echo $BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE
        >>> )
        imported module a
        bl_mockup_a_foo
        >>> (
        >>>     bl.module.import bashlink.logging
        >>>     bl_logging_set_level warn
        >>>     bl.module.import bashlink.mockup.c
        >>>     echo $BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE
        >>> )
        +bl.doctest.multiline_contains
        imported module b
        imported module c
        introduces a global unprefixed name: "foo123". Maybe it should be
        foo123

        Functions of nested imports are not attributed to the importing
        module, even if they are imported without namespace check.

        >>> (
        >>>     bl.module.import bashlink.mockup.d
        >>>     echo $BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE
        >>> )
        bl_mockup_d_after bl_mockup_d_before

        Modules may end with a nested import.

        >>> (
        >>>     bl.module.import bashlink.mockup.f
        >>>     echo $?
        >>> )
        0

        Modules can shorten their own scope name via scope rewrites.

        >>> (
        >>>     bl.module.import bashlink.logging
        >>>     bl_logging_set_level warn
        >>>     bl.module.import bashlink.mockup.e
        >>> ) 2>&1 | grep --invert-match "^imported module"
        warning: Module "bashlink.mockup.e" introduces a global unprefixed name: "unprefixed_function". Maybe it should be prefixed with "e", "e" or "E".
    '
    local caller_file_path="${BASH_SOURCE[1]}"
    if (( $# == 2 )); then
        caller_file_path="$2"
    fi
    if bl.module.is-imported "$1" "$caller_file_path"; then
        return 0
    fi
    # NOTE: We have to use "local" before to avoid shadowing the "$?" value.
    local result
    if bl_module_resolve_cached "$1" true "$caller_file_path"; then
        result="$BL_MODULE_RESOLVED"
        # NOTE: Parameter expansions instead of forking "sed" twice per
        # import. Result is "FILE_PATH/SCOPE_NAME".
        local -r file_path="${result%/*}"
        local scope_name="${result##*/}"
        if [ -d "$file_path" ]; then
            local sub_file_path
            for sub_file_path in "${file_path}"/*; do
                local excluded=false
                local excluded_name
                for excluded_name in "${BL_MODULE_DIRECTORY_NAMES_TO_IGNORE[@]}"
                do
                    if \
                        [ -d "$sub_file_path" ] && \
                        [ "$excluded_name" = "$(basename "$sub_file_path")" ]
                    then
                        excluded=true
                        break
                    fi
                done
                if ! $excluded; then
                    for excluded_name in "${BL_MODULE_FILE_NAMES_TO_IGNORE[@]}"
                    do
                        if \
                            [ -f "$sub_file_path" ] && \
                            [ "$excluded_name" = "$(basename "$sub_file_path")" ]
                        then
                            excluded=true
                            break
                        fi
                    done
                fi
                if ! $excluded; then
                    # shellcheck disable=SC1117
                    local name="$(
                        echo "$sub_file_path" | \
                            command sed \
                                --regexp-extended \
                                "s:${scope_name}/([^/]+):${scope_name}.\1:"
                    )"
                    bl.module.import "$name" "$caller_file_path"
                fi
            done
        else
            BL_MODULE_IMPORTED+=("$file_path")
            if $BL_MODULE_PREVENT_NAMESPACE_CHECK; then
                bl.module.import-raw "$file_path"
            else
                scope_name="$(
                    bl.module.remove-known-file-extension "$scope_name"
                )"
                bl.module.import-with-namespace-check \
                    "$file_path" \
                    "$scope_name"
            fi
        fi
    else
        echo "$BL_MODULE_RESOLVED" 1>&2
        return 1
    fi
}
alias bl.module.import-without-namespace-check=bl_module_import_without_namespace_check
bl_module_import_without_namespace_check() {
    local -r __documentation__='
        Imports given module without any namespace checks. Needed for internal
        usage.

        >>> bl.module.import-without-namespace-check bashlink.module; echo $?
        0
    '
    local caller_file_path="${BASH_SOURCE[1]}"
    if (( $# == 2 )); then
        caller_file_path="$2"
    fi
    if bl_module_resolve_cached "$1" "$caller_file_path"; then
        local -r file_path="$BL_MODULE_RESOLVED"
        if bl.module.is-imported "$1" "$file_path" "$caller_file_path"; then
            return 0
        fi
        BL_MODULE_IMPORTED+=("$file_path")
        bl.module.import-raw "$file_path"
    fi
}
alias bl.module.resolve=bl_module_resolve
bl_module_resolve() {
    local -r __documentation__='
        Resolves given module reference to its corresponding file path.

        If second parameter is set to "true" resolved scope name will also be
        printed with a "/" as delimiter.

        >>> bl.module.resolve bashlink.module
        +bl.doctest.contains
        /bashlink/module.sh

        >>> bl.module.resolve bashlink.mockup.a true
        +bl.doctest.contains
        /bashlink/mockup/a.sh/bashlink.mockup.a

        Relative references resolve to the same scope:

        >>> bl.module.resolve a true \
        >>>     "$(dirname "$(bl.module.resolve bashlink.mockup.a)")/b.sh"
        +bl.doctest.contains
        /bashlink/mockup/a.sh/bashlink.mockup.a
    '
    # NOTE: Check the in-memory copy first, the cache file (which may contain
    # entries written by other shells afterwards) second.
    local -r cache_key="${1}##${2:-}##${3:-}"
    if [[ -n "${BL_MODULE_NAME_RESOLVING_CACHE[$cache_key]+x}" ]]; then
        echo -n "${BL_MODULE_NAME_RESOLVING_CACHE[$cache_key]}"
        return 0
    fi
    # NOTE: We have to declare variable first to avoid shadowing the return
    # code coming from "awk". Only exact matches of all given arguments with an
    # absolute result count (e.g. "logging" should not hit
    # "bashlink.logging").
    local cached_result
    if \
        cached_result="$(
            command awk \
                -F '##' \
                -v reference="$1" \
                -v second="$2" \
                -v third="$3" \
                '
                    $1 == reference && $2 == second && $3 == third &&
                    $4 ~ /^\// {
                        print $4
                        found = 1
                        exit
                    }
                    END {exit !found}
                ' \
                "$BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH" \
                    2>/dev/null
        )"
    then
        echo -n "$cached_result"
        return 0
    fi

    local name="$1"
    local caller_path
    BL_MODULE_DECLARED_FUNCTION_NAMES_AFTER_SOURCE=''
    local -r current_path="$(dirname "$(dirname "$(
        bl.path.convert-to-absolute "${BASH_SOURCE[0]}"
    )")")"
    if (( $# == 1 )) || [ "${!#}" = true ] || [ "${!#}" = false ]; then
        caller_path="$(dirname "$(
            bl.path.convert-to-absolute "${BASH_SOURCE[1]}"
        )")"
    else
        caller_path="$(dirname "$(bl.path.convert-to-absolute "${!#}")")"
    fi
    local -r initial_caller_path="$(dirname "$(
        bl.path.convert-to-absolute "${BASH_SOURCE[-1]}"
    )")"

    local -r execution_path="$(pwd)"
    local file_path=''
    while true; do
        local extension
        local extension_description=''
        for extension in "${BL_MODULE_KNOWN_EXTENSIONS[@]}"; do
            if [[ "$extension_description" != '' ]]; then
                extension_description+=', '
            fi
            extension_description+="\"$extension\""
            # Try absolute file path reference.
            if [[ "$name" = /* ]]; then
                if [ -e "${name}${extension}" ]; then
                    file_path="${name}${extension}"
                    break
                fi
            else
                # Try relative to caller file path reference.
                if [ -e "${caller_path}/${name}${extension}" ]; then
                    file_path="${caller_path}/${name}${extension}"
                    break
                fi
                # Try relative to initial caller file path reference.
                if [[ -e "${initial_caller_path}/${name}${extension}" ]]; then
                    file_path="${initial_caller_path}/${name}${extension}"
                    break
                fi
                # Try relative to executer file path reference.
                if [ -e "${execution_path}/${name}${extension}" ]; then
                    file_path="${execution_path}/${name}${extension}"
                    break
                fi
                local path
                # Try locations in "$PATH" listed references.
                for path in ${PATH//:/ }; do
                    if [ -e "${path}/${name}${extension}" ]; then
                        file_path="${path}/${name}${extension}"
                        break
                    fi
                done
                if [ "$file_path" != '' ]; then
                    break
                fi
            fi

            # Try to find module in this library or this whole library itself.
            if [ -e "${current_path}/${name}${extension}" ]; then
                file_path="${current_path}/${name}${extension}"
                break
            fi

            if $BL_MODULE_RETRIEVE_REMOTE_MODULES; then
                local path_candidate="$(dirname "${BASH_SOURCE[0]}")/${name#bashlink.}${extension}"
                if [ "${name#bashlink.}" = "$name" ]; then
                    path_candidate="${BL_MODULE_REMOTE_MODULE_CACHE_PATH}/${name}${extension}"
                fi

                # Try if already downloaded remote module exists.
                if [ -e "$path_candidate" ]; then
                    file_path="$path_candidate"
                    break
                fi

                # Try to download needed module.
                local url
                for url in "${BL_MODULE_KNOWN_REMOTE_URLS[@]}"; do
                    local tidy_up=false
                    if ! [ -d "$(dirname "$path_candidate")" ]; then
                        tidy_up=true
                        mkdir --parents "$(dirname "$path_candidate")"
                    fi
                    if \
                        bl.module.download \
                            --show-error \
                            --silent \
                            "${url}/${name#bashlink.}${extension}" \
                                >"$path_candidate"
                    then
                        file_path="$path_candidate"
                        break
                    fi
                    # Do not leave a partial download behind which would be
                    # taken as an already retrieved module afterwards.
                    rm --force "$path_candidate"
                    if $tidy_up; then
                        rm --recursive "$(dirname "$path_candidate")"
                    fi
                done
            fi
        done
        if [ "$file_path" = '' ]; then
            local extension_pattern='('
            for extension in "${BL_MODULE_KNOWN_EXTENSIONS[@]}"; do
                extension_pattern+="$extension|"
            done
            extension_pattern+=')'

            # shellcheck disable=SC1117
            local new_name="$(
                echo "$name" | \
                    command sed \
                        --regexp-extended \
                        "s:\.([^.]+?)(\.$extension_pattern)?$:/\1\2:")"
            if [ "$new_name" = "$name" ]; then
                break
            else
                name="$new_name"
            fi
        else
            break
        fi
    done

    if [ "$file_path" = '' ]; then
        bl.module.log \
            error_exception \
            "Module file path for \"${1}\" could not be resolved for" \
            "\"${BASH_SOURCE[1]}\" in \"${caller_path}\"," \
            "\"${execution_path}\" or \"$current_path\" for one of the file" \
            "extension: ${extension_description}." || \
                return $?
    fi
    file_path="$(bl.path.convert-to-absolute "$file_path")"

    local result
    if [ "$2" = true ]; then
        local scope_name="$(basename "$1")"
        local -r library_path="$(dirname "$(
            bl.path.convert-to-absolute "${BASH_SOURCE[0]}"
        )")"
        if [[ "$file_path" == "$library_path"/* ]]; then
            # Derive scope from location to be independent of the reference
            # (e.g. "c" referenced from "mockup/b.sh" is "bashlink.mockup.c").
            scope_name="${file_path#"$library_path"/}"
            scope_name="bashlink.${scope_name//\//.}"
        elif \
            [[ "$file_path" == "$current_path"* ]] && \
            [[ "$(basename "$1")" != bashlink.* ]] && \
            [[ "$(basename "$1")" != bashlink ]]
        then
            scope_name="bashlink.$scope_name"
        fi
        result="$(bl.path.convert-to-absolute "$file_path")/$(
            bl_module_remove_known_file_extension "$scope_name")"
    else
        result="$(bl.path.convert-to-absolute "$file_path")"
    fi

    # NOTE: Only append (a single short write) since concurrent imports (e.g.
    # parallel doctests) share this file and rewriting it in place could hand
    # out partial content.
    echo "$1##$2##$3##$result" >>"$BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH"
    chmod o+rw "$BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH" &>/dev/null

    if $BL_MODULE_SYNC_BEFORE_RESOLVE; then
        sync
    fi

    echo -n "$result"
}
alias bl.module.resolve-cached=bl_module_resolve_cached
bl_module_resolve_cached() {
    local -r __documentation__='
        Like "bl.module.resolve" but stores the result in
        "BL_MODULE_RESOLVED" instead of printing it. Already known references
        are answered from memory without forking a subshell. Callers should
        pass the caller file path explicitly (as last argument) since the
        caller can not be derived via "BASH_SOURCE" through this wrapper.

        >>> bl.module.resolve-cached bashlink.module; echo $?
        >>> echo "$BL_MODULE_RESOLVED"
        +bl.doctest.multiline_contains
        0
        /bashlink/module.sh

        >>> bl.module.resolve-cached bashlink.module
        >>> [ "$BL_MODULE_RESOLVED" = "$(bl.module.resolve bashlink.module)" ]
        >>> echo $?
        0

        >>> bl.module.resolve-cached bashlink.not_existing; echo $?
        +bl.doctest.contains
        error: Module file path for "bashlink.not_existing" could not be
        1
    '
    local -r cache_key="${1}##${2:-}##${3:-}"
    if [[ -n "${BL_MODULE_NAME_RESOLVING_CACHE[$cache_key]+x}" ]]; then
        BL_MODULE_RESOLVED="${BL_MODULE_NAME_RESOLVING_CACHE[$cache_key]}"
        return 0
    fi
    local result
    if result="$(bl_module_resolve "$@")"; then
        # NOTE: The subshell above could not update the in-memory cache of
        # the current shell, so do it here.
        if [[ "$result" == /* ]]; then
            BL_MODULE_NAME_RESOLVING_CACHE[$cache_key]="$result"
        fi
        BL_MODULE_RESOLVED="$result"
        return 0
    fi
    BL_MODULE_RESOLVED="$result"
    return 1
}
alias bl.module.load-name-resolving-cache=bl_module_load_name_resolving_cache
bl_module_load_name_resolving_cache() {
    local -r __documentation__='
        Loads all entries of the resolving cache file into memory (first entry
        per key wins as in "bl.module.resolve"). Uses builtins only.

        >>> bl.module.load-name-resolving-cache; echo $?
        0
    '
    [ -f "$BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH" ] || \
        return 0
    local line
    local key
    local value
    while IFS= read -r line || [[ "$line" != '' ]]; do
        key="${line%##*}"
        value="${line##*##}"
        if \
            [[ "$value" == /* ]] && \
            [[ -z "${BL_MODULE_NAME_RESOLVING_CACHE[$key]+x}" ]]
        then
            BL_MODULE_NAME_RESOLVING_CACHE[$key]="$value"
        fi
    done <"$BL_MODULE_NAME_RESOLVING_CACHE_FILE_PATH"
    return 0
}
alias bl.module.remove-known-file-extension=bl_module_remove_known_file_extension
bl_module_remove_known_file_extension() {
    local -r __documentation__='
        Removes known file extension from given module references.

        >>> bl.module.remove-known-file-extension module.sh
        module
    '
    local -r name="$1"
    local extension
    for extension in "${BL_MODULE_KNOWN_EXTENSIONS[@]}"; do
        local result="${name%"$extension"}"
        if [[ "$name" != "$result" ]]; then
            echo "$result"
            return 0
        fi
    done
    echo "$1"
}
alias bl.module.rewrite-function-scope-name=bl_module_rewrite_function_scope_name
bl_module_rewrite_function_scope_name() {
    local -r __documentation__='
        Rewrite scope name. Usually needed to shorten a scope name.

        >>> bl.module.rewrite-function-scope-name bashlink.module
        bl.module

        >>> bl.module.rewrite-function-scope-name bashlink.prompt.main
        bl.prompt.main

        >>> bl.module.rewrite-function-scope-name bashlink
        bashlink

        >>> bl.module.rewrite-function-scope-name a-b+a
        a.b.a
    '
    local resolved_scope_name="$1"
    local rewrite
    for rewrite in "${BL_MODULE_FUNCTION_SCOPE_REWRITES[@]}"; do
        resolved_scope_name="$(
            echo "$resolved_scope_name" | \
                command sed --regexp-extended "s/$rewrite"
        )"
    done
    echo "$resolved_scope_name"
}
alias bl.module.rewrite-global-scope-name=bl_module_rewrite_global_scope_name
bl_module_rewrite_global_scope_name() {
    local -r __documentation__='
        Rewrite scope name. Usually needed to shorten a scope name.

        >>> bl.module.rewrite-global-scope-name BASHLINK_MODULE
        BL_MODULE

        >>> bl.module.rewrite-global-scope-name BASHLINK.PROMPT.MAIN
        BL_PROMPT_MAIN

        >>> bl.module.rewrite-global-scope-name a-b+a
        a_b_a
    '
    local resolved_scope_name="$1"
    local rewrite
    for rewrite in "${BL_MODULE_GLOBAL_SCOPE_REWRITES[@]}"; do
        resolved_scope_name="$(
            echo "$resolved_scope_name" | \
                command sed --regexp-extended "s/$rewrite"
        )"
    done
    echo "$resolved_scope_name"
}
# endregion
bl_module_load_name_resolving_cache
# region vim modline
# vim: set tabstop=4 shiftwidth=4 expandtab:
# vim: foldmethod=marker foldmarker=region,endregion:
# endregion
