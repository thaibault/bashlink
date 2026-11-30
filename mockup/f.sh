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
# region import
# shellcheck source=../module.sh
source "$(dirname "${BASH_SOURCE[0]}")/../module.sh"
# endregion
bl_mockup_f() {
    true
}
# NOTE: Ends with a nested import (without namespace check) to check that
# sourcing this module still succeeds since the import's return code is the one
# of this module.
BL_MODULE_PREVENT_NAMESPACE_CHECK=true bl_module_import bashlink.mockup.d
# region vim modline
# vim: set tabstop=4 shiftwidth=4 expandtab:
# vim: foldmethod=marker foldmarker=region,endregion:
# endregion
