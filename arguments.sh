#!/usr/bin/env bash
# -*- coding: utf-8 -*-
# region header
# Copyright Torben Sickert (info["~at~"]tsickert.com) 16.12.2012

# License
# -------

# This library written by Torben Sickert stands under a creative commons naming
# 4.0 international license.
# See https://creativecommons.org/licenses/by/4.0/deed.de
# endregion
# shellcheck disable=SC2016,SC2034,SC2155
# region import
# NOTE: We cannot import the logging module to avoid a dependency cycle.
# shellcheck source=./module.sh
source "$(dirname "${BASH_SOURCE[0]}")/module.sh"
bl.module.import bashlink.array
# endregion
# region variables
declare -gr BL_ARGUMENTS__DOCUMENTATION__='
    The arguments module provides an argument parser that can be used in
    functions and scripts.

    Different functions are provided in order to parse an arguments array.

    >>> _() {
    >>>     local value
    >>>     bl.arguments.set "$@"
    >>>     bl.arguments.get-parameter param1 value
    >>>     echo "param1: $value"
    >>>     bl.arguments.get-keyword keyword2 value
    >>>     echo "keyword2: $value"
    >>>     bl.arguments.get-flag --flag4 value
    >>>     echo "--flag4: $value"
    >>>     # NOTE: Get the positionals last
    >>>     bl.arguments.get-positional 1 value
    >>>     echo 1: "$value"
    >>>     # Alternative way to get positionals: Set the arguments array to
    >>>     # to all unparsed arguments.
    >>>     bl.arguments.apply-new
    >>>     echo 1: "$1"
    >>> }
    >>> _ param1 value1 keyword2=value2 positional3 --flag4
    param1: value1
    keyword2: value2
    --flag4: true
    1: positional3
    1: positional3
'
declare -ag BL_ARGUMENTS_NEW=()
# endregion
# region functions
alias bl.arguments.apply-new='set -- "${BL_ARGUMENTS_NEW[@]}"'
bl_arguments_apply_new() {
    local -r __documentation__='
        Call this function after you are finished with argument parsing. The
        arguments array ($@) will then contain all unparsed arguments that are
        left.

        >>> bl.arguments.set a "b c"
        >>> bl.arguments.apply-new
        >>> echo "$#: $2"
        2: b c
    '
    # NOTE: Implemented as alias.
    true
}
alias bl.arguments.get-flag=bl_arguments_get_flag
bl_arguments_get_flag() {
    local -r __documentation__='
        Sets `variable_name` to `true` if flag (or on of its aliases) is
        contained in the argument array (see `bl.arguments.set`).

        ```bash
            bl.arguments.get-flag flag [flag_aliases...] variable_name
        ```

        >>> bl.arguments.set other_param1 --foo other_param2
        >>> local foo bar
        >>> bl.arguments.get-flag --foo -f foo
        >>> echo $foo
        >>> bl.arguments.get-flag --bar bar
        >>> echo $bar
        >>> echo "${BL_ARGUMENTS_NEW[@]}"
        true
        false
        other_param1 other_param2
        >>> bl.arguments.set -f
        >>> local foo
        >>> bl.arguments.get-flag --foo -f foo
        >>> echo $foo
        true
    '
    local -a flag_aliases
    read -r -a flag_aliases <<< "$(bl.array.slice :-1 "$@")"
    local -r variable_name="$(bl.array.slice -1 "$@")"
    local -a new_arguments=()
    printf -v "$variable_name" false
    local argument
    for argument in "${BL_ARGUMENTS_NEW[@]:-}"; do
        local match=false
        local flag
        for flag in "${flag_aliases[@]}"; do
            if [ "$argument" = "$flag" ]; then
                match=true
                printf -v "$variable_name" true
            fi
        done
        $match || \
            new_arguments+=("$argument")
    done
    BL_ARGUMENTS_NEW=("${new_arguments[@]:+${new_arguments[@]}}")
}
alias bl.arguments.get-keyword=bl_arguments_get_keyword
bl_arguments_get_keyword() {
    local -r __documentation__='
        Sets `variable_name` to the value of `keyword` the argument array (see
        `bl.arguments.set`) contains `keyword=value`.

        ```bash
            bl.arguments.get-keyword keyword variable_name
        ```

        >>> local foo
        >>> bl.arguments.set other_param1 foo=bar baz=baz other_param2
        >>> bl.arguments.get-keyword foo foo
        >>> echo $foo
        >>> echo "${BL_ARGUMENTS_NEW[@]}"
        bar
        other_param1 baz=baz other_param2
        >>> local foo
        >>> bl.arguments.set other_param1 foo=bar baz=baz other_param2
        >>> bl.arguments.get-keyword foo
        >>> echo $foo
        >>> bl.arguments.get-keyword baz foo
        >>> echo $foo
        bar
        baz

        Values are taken over as they are (not evaluated):

        >>> local foo
        >>> bl.arguments.set "foo=a b \$(echo injected)"
        >>> bl.arguments.get-keyword foo
        >>> echo "$foo"
        a b $(echo injected)
    '
    local -r keyword="$1"
    local variable="$1"
    [[ "${2:-}" != '' ]] && \
        variable="$2"
    local argument key BL_ARGUMENTS__TEMPORARY_VALUE__
    local new_arguments=()
    for argument in "${BL_ARGUMENTS_NEW[@]:-}"; do
        if [[ "$argument" == *=* ]]; then
            IFS='=' read -r key BL_ARGUMENTS__TEMPORARY_VALUE__ <<<"$argument"
            if [[ "$key" == "$keyword" ]]; then
                printf -v "$variable" '%s' "$BL_ARGUMENTS__TEMPORARY_VALUE__"
            else
                new_arguments+=("$argument")
            fi
        else
            new_arguments+=("$argument")
        fi
    done
    BL_ARGUMENTS_NEW=("${new_arguments[@]:+${new_arguments[@]}}")
}
alias bl.arguments.get-parameter=bl_arguments_get_parameter
bl_arguments_get_parameter() {
    local -r __documentation__='
        Sets `variable_name` to the field following `parameter` (or one of the
        `parameter_aliases`) from the argument array (see `bl.arguments.set`).

        ```bash
            bl.arguments.get-parameter parameter [parameter_aliases...] variable_name
        ```

        ```bash
            bl.arguments.get-parameter --log-level -l loglevel
        ```

        >>> local foo
        >>> bl.arguments.set other_param1 --foo bar other_param2
        >>> bl.arguments.get-parameter --foo -f foo
        >>> echo $foo
        >>> echo "${BL_ARGUMENTS_NEW[@]}"
        bar
        other_param1 other_param2

        Values are taken over as they are (not evaluated):

        >>> local foo
        >>> bl.arguments.set --foo "a b \$(echo injected)"
        >>> bl.arguments.get-parameter --foo foo
        >>> echo "$foo"
        a b $(echo injected)
    '
    # shellcheck disable=SC2207
    local -ar parameter_aliases=($(bl.array.slice :-1 "$@"))
    local -r variable="$(bl.array.slice -1 "$@")"
    local match=false
    local new_arguments=()
    local index
    for index in "${!BL_ARGUMENTS_NEW[@]}"; do
        local argument="${BL_ARGUMENTS_NEW[$index]}"
        if $match; then
            match=false
            continue
        fi
        match=false
        local parameter
        for parameter in "${parameter_aliases[@]}"; do
            if [ "$argument" = "$parameter" ]; then
                printf \
                    -v "$variable" \
                    '%s' \
                    "${BL_ARGUMENTS_NEW[index + 1]:-}"
                match=true
                break
            fi
        done
        if ! $match; then
            new_arguments+=("$argument")
        fi
    done
    BL_ARGUMENTS_NEW=("${new_arguments[@]:+${new_arguments[@]}}")
}
alias bl.arguments.get-positional=bl_arguments_get_positional
bl_arguments_get_positional() {
    local -r __documentation__='
        Get the positional parameter at `index`. Use after extracting
        parameters, keywords and flags.

        ```bash
            bl.arguments.get-positional index variable_name
        ```

        >>> bl.arguments.set parameter foo --flag pos1 pos2 --keyword=foo
        >>> bl.arguments.get-flag --flag _
        >>> bl.arguments.get-parameter parameter _
        >>> bl.arguments.get-keyword --keyword _
        >>> local positional1 positional2
        >>> bl.arguments.get-positional 1 positional1
        >>> bl.arguments.get-positional 2 positional2
        >>> echo "$positional1 $positional2"
        pos1 pos2

        Values are taken over as they are (not evaluated):

        >>> local positional
        >>> bl.arguments.set "a b \$(echo injected)"
        >>> bl.arguments.get-positional 1 positional
        >>> echo "$positional"
        a b $(echo injected)
    '
    local -i index="$1"
    (( index-- ))
    local -r variable="$2"
    printf -v "$variable" '%s' "${BL_ARGUMENTS_NEW[index]:-}"
}
alias bl.arguments.set=bl_arguments_set
bl_arguments_set() {
    local -r __documentation__='
        Set the array this module should work on. After getting the desired
        arguments, the new argument array can be accessed via
        `bl_arguments_new`. This new array contains all remaining arguments.

        ```
            bl.arguments.set argument1 argument2 ...
        ```

        >>> bl.arguments.set a "b c"
        >>> echo "${#BL_ARGUMENTS_NEW[@]}: ${BL_ARGUMENTS_NEW[1]}"
        2: b c
    '
    BL_ARGUMENTS_NEW=("$@")
}
alias bl.arguments.wrapper-with-minimum-number-of-arguments=bl_arguments_wrapper_with_minimum_number_of_arguments
bl_arguments_wrapper_with_minimum_number_of_arguments() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Supports default arguments with a minimum number of arguments for
        functions by wrapping them. Runs `sub_program` with arguments `all`,
        `--log-level` and `warning` if not at least two arguments are given to
        `program_name`:

        ```bash
            program_name $(bl.arguments.wrapper-with-minimum-number-of-arguments \
                NUMBER_OF_DEFAULT_ARGUMENTS \
                MINIMUM_NUMBER_OF_ARGUMENTS_TO_OVERWRITE_DEFAULT_ARGUMENTS \
                DEFAULT_ARGUMENTS* \
                $@
            )
        ```

        >>> _() {
        >>>     echo sub_program \
        >>>         $(bl.arguments.wrapper-with-minimum-number-of-arguments 3 2 \
        >>>         all --log-level warning $@)
        >>> }
        >>> _
        >>> _ a
        >>> _ a b
        >>> _ a b c
        sub_program all --log-level warning
        sub_program all --log-level warning
        sub_program a b
        sub_program a b c
    '
    if [ $# -le $(( $1 + $2 + 1 )) ]; then
        # Output default arguments.
        # shellcheck disable=SC2068
        bl.module.log-plain ${@:3:$1}
        return $?
    fi
    # Output given arguments.
    # shellcheck disable=SC2068
    bl.module.log-plain ${@:3+$1}
}
# NOTE: Depends on "bl.arguments.wrapper-with-minimum-number-of-arguments"
alias bl.arguments.default-wrapper=bl_arguments_default_wrapper
bl_arguments_default_wrapper() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Wrapper function for
        `bl.arguments.wrapper-with-minimum-number-of-arguments` with second
        parameter is setted to `1`.

        Runs `sub_program` with arguments `all`, `--log-level` and `warning` if
        not at least one arguments are given to `program`.

        >>> _() {
        >>>     echo sub_program $(bl.arguments.default-wrapper 3 all \
        >>>         --log-level warning $@)
        >>> }
        >>> _
        >>> _ a
        >>> _ a b
        sub_program all --log-level warning
        sub_program a
        sub_program a b
    '
    # shellcheck disable=SC2068,SC2086
    bl.arguments.wrapper-with-minimum-number-of-arguments $1 1 ${@:2}
}
# endregion
# region vim modline
# vim: set tabstop=4 shiftwidth=4 expandtab:
# vim: foldmethod=marker foldmarker=region,endregion:
# endregion
