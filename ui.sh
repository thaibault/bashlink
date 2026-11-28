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
# shellcheck source=./module.sh
source "$(dirname "${BASH_SOURCE[0]}")/module.sh"
bl.module.import bashlink.exception
# NOTE: We need to import logging to active alternate output file descriptors.
bl.module.import bashlink.logging
# endregion
# region variables
declare -gr BL_UI__DOCUMENTATION__='
    This module provides helper methods to use low level graphical interfaces.
'
declare -agr BL_UI__DEPENDENCIES__=(dialog)
# endregion
# region functions
alias bl.ui.dialog=bl_ui_dialog
bl_ui_dialog() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Shows a dialog box. Forwards all given parameter to dialog.

        ```
            bl.ui.dialog \
                --clear \
                --insecure \
                --title Password \
                --passwordbox "" 0 0
        ```

        Example systemd service file configuration for inputs during boot:

        ```
            [Unit]
            ...

            [Service]
            ...
            Type=oneshot
            ExecStart=/usr/bon/ask_for_something
            IgnoreSIGPIPE=no
            KillMode=process
            StandardInput=tty-force
            StandardOutput=inherit
            StandardError=inherit
            TasksMax=infinity
            ...

            [Install]
            ...
        ```
    '
    local -i return_code
    local -r output_buffer_file_path="$(mktemp --suffix=-bashlink-ui-input)"
    bl.exception.try
    {
        dialog "$@" 1>&5 2>"$output_buffer_file_path"
        return_code=$?
        cat "$output_buffer_file_path"
    }
    bl.exception.catch-single
    {
        # NOTE: "BL_EXCEPTION_RETURN_CODE" is local to "bl.exception.exit-try"
        # so we take its return code which forwards the one of "dialog" (e.g.
        # "1" for "Cancel" or "255" for "ESC").
        return_code=$?
        rm --force "$output_buffer_file_path"
        return "$return_code"
    }
    # shellcheck disable=SC2317
    rm --force "$output_buffer_file_path"
    # shellcheck disable=SC2317
    return "$return_code"
}
alias bl.ui.input-password=bl_ui_input_password
bl_ui_input_password() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Shows a password input dialog box. Forwards all given parameter to
        dialog.

        ```
            bl.ui.input-password >/plain_password.txt
        ```

        ```
            bl.ui.input-password "Give me a password" >/plain_password.txt
        ```
    '
    local title=Password
    if [[ "$1" != '' ]]; then
        title="$1"
    fi
    bl.ui.dialog --clear --insecure --title "$title" --passwordbox '' 0 0
}
alias bl.ui.input-text='bl.ui.dialog --clear --inputbox RZ-Login 0 0'
alias bl.ui.input-text=bl_ui_input_text
bl_ui_input_text() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Shows a text input dialog box. Forwards all given parameter to dialog.

        ```
            bl.ui.input-text "Give me a your name" >/input.txt
        ```
    '
    local title=Login
    if [[ "$1" != '' ]]; then
        title="$1"
    fi
    bl.ui.dialog --clear --inputbox "$title" 0 0
}
# endregion
# region vim modline
# vim: set tabstop=4 shiftwidth=4 expandtab:
# vim: foldmethod=marker foldmarker=region,endregion:
# endregion
