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
# shellcheck source=./globals.sh
# shellcheck source=./module.sh
source "$(dirname "${BASH_SOURCE[0]}")/module.sh"
bl.module.import bashlink.globals
bl.module.import bashlink.logging
bl.module.import bashlink.path
# endregion
# region variables
declare -gr BL_FILESYSTEM__DOCUMENTATION__='
    Provides filesystem aware utility functions.
'
declare -gr BL_FILESYSTEM__DEPENDENCIES__=(pv)
# shellcheck disable=SC1004
declare -gr BL_FILESYSTEM__DOCTEST_SETUP__='
    # Runs before each test:
    # region import
    bl.module.import bashlink.array
    # endregion
    blkid() {
        if [[ "${@: -1}" != "/dev/sda2" ]]; then
            return 0
        fi
        cat <<EOF
gpt
only discoverable by blkid
boot_partition
192d8b9e
EOF
    }
    btrfs() {
        if [ "$1" = "subvolume" ] && [ "$2" = snapshot ]; then
            shift
            shift
            echo btrfs subvolume snapshot "$@"
        fi
        if [ "$1" = send ]; then
            shift
            echo btrfs send "$@"
        fi
        if [ "$1" = receive ]; then
            cat - # print stdin
            shift
            echo btrfs receive "$@"
        fi
        if [ "$1" = subvolume ] && [ "$2" = list ] && [ "${!#}" = /root ]; then
            echo '\'' ID 256 parent 5 top level 5 path __active
                ID 259 parent 256 top level 256 path __active/var
                ID 258 parent 256 top level 256 path __active/usr
                ID 257 parent 256 top level 256 path __active/home
                ID 1661 parent 5 top level 5 path __snapshot/backup_last
                ID 1662 parent 1661 top level 1661 path __snapshot/backup_last/var
                ID 1663 parent 1661 top level 1661 path __snapshot/backup_last/usr
                ID 1664 parent 1661 top level 1661 path __snapshot/backup_last/home'\''
        fi
        local paths=(
            /root/__active
            /root/__active/var
            /root/__active/usr
            /root/__active/home
            /root/__snapshot/backup_last
            /root/__snapshot/backup_last/var
            /root/__snapshot/backup_last/usr
            /root/__snapshot/backup_last/home
        )
        if [ "$1" = subvolume ] && [ "$2" = show ]; then
            if [ "$3" = /root ]; then
                cat <<EOF
Name:             <FS_TREE>
UUID:             123456ab-abc1-2345
EOF
                return 0
            fi
            # Check if subvolume present and return error if not.
            bl.array.contains "$3" "${paths[@]}"
            return $?
        fi
        if [ "$1" = subvolume ] && [ "$2" = delete ]; then
            # Check if subvolume present and return error if not.
            bl.array.contains "$3" "${paths[@]}"
            return $?
        fi
    }
    lsblk() {
        if [ "${@: -1}" = "" ]; then
            echo "lsblk: : not a block device"
            return 1
        fi
        if [[ "${@: -1}" != "/dev/sdb" ]]; then
            cat <<EOF
/dev/sda disk
/dev/sda1 part SYSTEM_LABEL 0x7
/dev/sda2 part
EOF
        fi
        if [[ "${@: -1}" != "/dev/sda" ]]; then
            cat <<EOF
/dev/sdb disk
/dev/sdb1 part boot_partition
/dev/sdb2 part system_partition
EOF
        fi
    }
    mv() {
        echo mv "$@"
    }
    pv() {
        cat - | tr -d "\n" # print stdin
        echo -n " | pv | "
    }
    rmdir() {
        echo rmdir "$@"
    }
'
# endregion
# region functions
## region btrfs
alias bl.filesystem.btrfs-is-root=bl_filesystem_btrfs_is_root
bl_filesystem_btrfs_is_root() {
    local -r __documentation__='
        >>> bl.filesystem.btrfs-is-root /root; echo $?
        0
        >>> bl.filesystem.btrfs-is-root /root/foo; echo $?
        1
    '
    (
        btrfs subvolume show "$1" | \
            command grep 'is btrfs root'
    ) &>/dev/null || \
        (
            btrfs subvolume show "$1" | \
                command grep 'is toplevel'
        ) &>/dev/null || \
            (
                btrfs subvolume show "$1" | \
                    command grep 'Name:.*<FS_TREE>'
            ) &>/dev/null || \
                return 1
}
# NOTE: Depends on "bl.filesystem.btrfs-is-root"
alias bl.filesystem.btrfs-find-root=bl_filesystem_btrfs_find_root
bl_filesystem_btrfs_find_root() {
    local -r __documentation__='
        Returns absolute path to btrfs root.

        >>> bl.filesystem.btrfs-find-root /root/__active
        /root
        >>> bl.filesystem.btrfs-find-root /root/__snapshot/backup_last
        /root
        >>> bl.filesystem.btrfs-find-root /not/a/valid/mountpoint; echo $?
        1
    '
    local path="$1"
    while true; do
        if bl.filesystem.btrfs-is-root "$path"; then
            echo "$path"
            return 0
        fi
        [ "$path" = / ] && \
            return 1
        path="$(dirname "$path")"
    done
}
# NOTE: Depends on "bl.filesystem.btrfs-is-root"
alias bl.filesystem.btrfs-subvolume-filter=bl_filesystem_btrfs_subvolume_filter
bl_filesystem_btrfs_subvolume_filter() {
    local -r __documentation__='
        >>> bl.filesystem.btrfs-subvolume-filter /root parent 256
        ID 259 parent 256 top level 256 path __active/var
        ID 258 parent 256 top level 256 path __active/usr
        ID 257 parent 256 top level 256 path __active/home
        >>> bl.filesystem.btrfs-subvolume-filter /root id 256
        ID 256 parent 5 top level 5 path __active
    '
    local -r btrfs_root="$(readlink --canonicalize "$1")"
    bl.filesystem.btrfs-is-root "$btrfs_root" || \
        return 1
    local -r target_key="$2"
    local -r target_value="$3"
    local entry
    btrfs subvolume list -p "$btrfs_root" | \
        while read -r entry; do
            local value="$(
                bl.filesystem.btrfs-get-subvolume-list-field \
                    "$target_key" \
                    "$entry"
            )"
            if [ "$value" = "$target_value" ]; then
                echo "$entry"
            fi
        done
}
alias bl.filesystem.btrfs-is-subvolume=bl_filesystem_btrfs_is_subvolume
bl_filesystem_btrfs_is_subvolume() {
    local -r __documentation__='
        Checks if path is a subvolume. Note: The btrfs root is also a
        subvolume.

        >>> bl.filesystem.btrfs-is-subvolume /root; echo $?
        0
        >>> bl.filesystem.btrfs-is-subvolume /root/__active; echo $?
        0
        >>> bl.filesystem.btrfs-is-subvolume /root/__active/usr; echo $?
        0
        >>> bl.filesystem.btrfs-is-subvolume /root/__active/etc; echo $?
        1
    '
    btrfs subvolume show "$1" &>/dev/null
}
# NOTE: Depends on "bl.filesystem.btrfs_subvolume", "bl.filesystem.btrfs-subvolume-filter"
alias bl.filesystem.btrfs-get-child-volumes=bl_filesystem_btrfs_get_child_volumes
bl_filesystem_btrfs_get_child_volumes() {
    local -r __documentation__='
        Returns absolute paths to subvolumes.

        >>> bl.filesystem.btrfs-get-child-volumes /root/__active
        /root/__active/var
        /root/__active/usr
        /root/__active/home
        >>> bl.filesystem.btrfs-get-child-volumes /root/__snapshot/backup_last
        /root/__snapshot/backup_last/var
        /root/__snapshot/backup_last/usr
        /root/__snapshot/backup_last/home
    '
    local -r volume="$1"
    bl.filesystem.btrfs-is-subvolume "${volume}" || \
        return 1
    local -r btrfs_root="$(bl.filesystem.btrfs-find-root "$volume")"
    local -r volume_relative="$(
        bl.path.convert-to-relative "$btrfs_root" "$volume")"
    local entry="$(
        bl.filesystem.btrfs-subvolume-filter "$btrfs_root" path "$volume_relative")"
    local -r volume_id="$(
        bl.filesystem.btrfs-get-subvolume-list-field id "$entry")"
    bl.filesystem.btrfs-subvolume-filter "$btrfs_root" parent "$volume_id" | \
        while read -r entry; do
            echo "${btrfs_root}/$(
                bl.filesystem.btrfs-get-subvolume-list-field path "$entry")"
        done
}
alias bl.filesystem.btrfs-get-subvolume-list-field=bl_filesystem_btrfs_get_subvolume_list_field
bl_filesystem_btrfs_get_subvolume_list_field() {
    local -r __documentation__='
        >>> local entry="$(btrfs subvolume list /root | head -n1)"
        >>> bl.filesystem.btrfs-get-subvolume-list-field path "$entry"
        >>> bl.filesystem.btrfs-get-subvolume-list-field ID "$entry"
        >>> bl.filesystem.btrfs-get-subvolume-list-field parent "$entry"
        __active
        256
        5
    '
    local -r target="$1"
    local entry
    read -r -a entry <<< "$2"
    local found=false
    local field
    for field in "${entry[@]}"; do
        if $found; then
            echo "$field"
            break
        fi
        # case insensitive match (bash >= 4)
        if [ "${field,,}" = "${target,,}" ]; then
            found=true
        fi
    done
}
alias bl.filesystem.btrfs-subvolume-set-read-only=bl_filesystem_btrfs_subvolume_set_read_only
bl_filesystem_btrfs_subvolume_set_read_only() {
    local -r __documentation__='
        Make subvolume writable or readonly. Also applies to child subvolumes.
    '
    local -r volume="$1"
    local read_only="$2"
    [ "$read_only" = '' ] && \
        read_only=true
    # if setting to writable set top volume first
    $read_only || \
        btrfs property set -ts "$volume" ro "$read_only"
    local child
    bl.filesystem.btrfs-get-child-volumes "$volume" | \
        while read -r child; do
            btrfs property set -ts "$child" ro "$read_only"
        done
    # if setting to read_only set top volume last
    if $read_only; then
        btrfs property set -ts "$volume" ro "$read_only"
    fi
}
# NOTE: Depends on "bl.filesystem.btrfs-subvolume-set-read-only"
alias bl.filesystem.btrfs-send=bl_filesystem_btrfs_send
bl_filesystem_btrfs_send() {
    local -r __documentation__='
        Sends snapshots.

        >>> bl.filesystem.btrfs-send /root/__active /backup/__active_backup
        btrfs send /root/__active | pv | btrfs receive /backup
        btrfs send /root/__active/var | pv | btrfs receive /backup/__active
        btrfs send /root/__active/usr | pv | btrfs receive /backup/__active
        btrfs send /root/__active/home | pv | btrfs receive /backup/__active
        mv /backup/__active /backup/__active_backup
    '
    local -r volume="$1"
    local -r volume_name="$(basename "$1")"
    local -r target_path="$2"
    local -r target_directory_path="$(dirname "$2")"
    # Note btrfs send can only operate on read-only snapshots
    bl.filesystem.btrfs-subvolume-set-read-only "$volume" true
    btrfs send "$volume" | \
        pv --progress --timer --rate --average-rate --bytes | \
        btrfs receive "$target_directory_path"
    # Note btrfs receive can only create the subdirs if not read-only
    bl.filesystem.btrfs-subvolume-set-read-only \
        "${target_directory_path}/$volume_name" false
    local child
    bl.filesystem.btrfs-get-child-volumes "$volume" | while read -r child; do
        btrfs send "$child" | \
            pv --progress --timer --rate --average-rate --bytes | \
            btrfs receive "${target_directory_path}/${volume_name}"
    done
    mv "${target_directory_path}/$volume_name" "$target_path"
    bl.filesystem.btrfs-subvolume-set-read-only "$volume" false
}
# NOTE: Depends on "bl.filesystem.btrfs-subvolume-set-read-only"
alias bl.filesystem.btrfs-send-update=bl_filesystem_btrfs_send_update
bl_filesystem_btrfs_send_update() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Update snapshot (needs backing snapshot).

        >>> bl.filesystem.btrfs-send-update /root/__active \
        >>>     /root/backing \
        >>>     /backup
        btrfs send -p /root/backing /root/__active | pv | btrfs receive /backup
        rmdir /backup/__active/var
        btrfs send -p /root/backing/var /root/__active/var | pv | btrfs receive /backup/__active
        rmdir /backup/__active/usr
        btrfs send -p /root/backing/usr /root/__active/usr | pv | btrfs receive /backup/__active
        rmdir /backup/__active/home
        btrfs send -p /root/backing/home /root/__active/home | pv | btrfs receive /backup/__active
    '
    local -r volume="$1"
    local -r volume_name="$(basename "$1")"
    local -r backing_snapshot="$2"
    local -r target="$3"
    # Note btrfs send can only operate on read-only snapshots
    bl.filesystem.btrfs-subvolume-set-read-only "$volume" true
    bl.filesystem.btrfs-subvolume-set-read-only "$backing_snapshot" true
    btrfs send -p "$backing_snapshot" "$volume" | \
        pv --progress --timer --rate --average-rate --bytes | \
        btrfs receive "$target"
    # Note btrfs receive can only create the subdirs if not read-only
    bl.filesystem.btrfs-subvolume-set-read-only "${target}/${volume_name}" false
    local child child_relative
    bl.filesystem.btrfs-get-child-volumes "$volume" | while read -r child; do
        child_relative="$(bl.path.convert-to-relative "$volume" "$child")"
        rmdir "${target}/${volume_name}/${child_relative}"
        btrfs send -p "${backing_snapshot}/${child_relative}" "$child" | \
            pv --progress --timer --rate --average-rate --bytes | \
            btrfs receive "${target}/${volume_name}"
    done
    bl.filesystem.btrfs-subvolume-set-read-only "$volume" false
}
alias bl.filesystem.btrfs-snapshot=bl_filesystem_btrfs_snapshot
bl_filesystem_btrfs_snapshot() {
    local -r __documentation__='
        Make snapshot of subvolume.

        >>> bl.filesystem.btrfs-snapshot /root/__active /backup/__active_backup
        btrfs subvolume snapshot /root/__active /backup/__active_backup
        rmdir /backup/__active_backup/var
        btrfs subvolume snapshot /root/__active/var /backup/__active_backup/var
        rmdir /backup/__active_backup/usr
        btrfs subvolume snapshot /root/__active/usr /backup/__active_backup/usr
        rmdir /backup/__active_backup/home
        btrfs subvolume snapshot /root/__active/home /backup/__active_backup/home

        Third parameter can be used to exclude a subvolume (currently only one)
        >>> bl.filesystem.btrfs-snapshot /root/__active /backup/__active_backup usr
        btrfs subvolume snapshot /root/__active /backup/__active_backup
        rmdir /backup/__active_backup/var
        btrfs subvolume snapshot /root/__active/var /backup/__active_backup/var
        rmdir /backup/__active_backup/home
        btrfs subvolume snapshot /root/__active/home /backup/__active_backup/home
    '
    local -r volume="$1"
    local -r target="$2"
    local -r exclude="$3"
    btrfs subvolume snapshot "${volume}" "${target}"
    local child child_relative
    bl.filesystem.btrfs-get-child-volumes "$volume" | while read -r child; do
        child_relative="$(bl.path.convert-to-relative "$volume" "$child")"
        if [ "$child_relative" != "$exclude" ]; then
            rmdir "${target}/${child_relative}"
            btrfs subvolume snapshot "${child}" "${target}/${child_relative}"
        fi
    done
}
alias bl.filesystem.btrfs-subvolume-backup=bl_filesystem_btrfs_subvolume_backup
bl_filesystem_btrfs_subvolume_backup() {
    local -r __documentation__='
        Create, delete or list system backups.

        ```bash
            bl.filesystem.btrfs-subvolume-backup
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup help
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup list
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup list /
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup create
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup create /dev/sda
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup create PARTLABEL=system
        ```

        ```bash
            bl.filesystem.btrfs-subvolume-backup delete /dev/sda root-backup
        ```

        Deleting without a valid subvolume name neither mounts nor deletes
        anything:

        >>> sudo() { echo sudo "$@"; }
        >>> bl.filesystem.btrfs-subvolume-backup delete /dev/sda; echo $?
        >>> bl.filesystem.btrfs-subvolume-backup delete /dev/sda ..; echo $?
        +bl.doctest.multiline_ellipsis
        ...
        1
        ...
        1

        A failing mount stops before deleting:

        >>> sudo() { [ "$1" != mount ] && echo sudo "$@"; }
        >>> bl.filesystem.btrfs-subvolume-backup delete /dev/sda backup; echo $?
        1

        Otherwise given subvolume is deleted:

        >>> sudo() { echo sudo "$@"; }
        >>> bl.filesystem.btrfs-subvolume-backup delete /dev/sda root-backup
        sudo mount /dev/sda /mnt
        sudo btrfs subvolume delete /mnt/root-backup
        sudo umount /mnt
    '
    local action=list
    local target=PARTLABEL=system
    if [ "$1" = create ]; then
        action=create
        shift
    elif [ "$1" = delete ]; then
        action=delete
        shift
    elif [ "$1" = list ]; then
        target=/
        shift
    fi
    if [[ "$1" != '' ]]; then
        target="$1"
        shift
    fi

    if [ "$action" = create ]; then
        sudo umount /mnt &>/dev/null
        sudo mount "$target" /mnt || \
            return $?
        local -r timestamp="$(date +"%d-%m-%yT%T:%S")"
        local -i result=0
        if sudo btrfs subvolume snapshot \
            /mnt/root "/mnt/root-backup-${timestamp}"
        then
            # NOTE: Autocompletion should be done by sudo. Not bash as user.
            sudo bash -c "cp --recursive /boot/* \"/mnt/root-backup-${timestamp}/boot/\"" || \
                result=$?
        else
            result=$?
        fi
        sudo umount /mnt
        return $result
    elif [ "$action" = delete ]; then
        local name="${1:-}"
        if [[ "$name" != '' ]]; then
            name="$(basename "$name")"
        fi
        # NOTE: Never delete the mount point itself or anything outside it.
        if [[ "$name" == '' || "$name" == . || "$name" == .. || "$name" == / ]]
        then
            bl.logging.error Missing given subvolume name to delete.
            return 1
        fi
        sudo umount /mnt &>/dev/null
        sudo mount "$target" /mnt || \
            return $?
        local -i result=0
        sudo btrfs subvolume delete "/mnt/${name}" || \
            result=$?
        sudo umount /mnt
        return $result
    elif [ "$action" = list ]; then
        sudo btrfs subvolume list "$target"
    else
        bl.logging.cat << EOF
bl.filesystem.btrfs-subvolume-backup create|delete|help|list [DEVICE|LOCATION] [SUBVOLUME_NAME]
EOF
    fi
}
alias bl.filesystem.btrfs-subvolume-backup-autocomplete=bl_filesystem_btrfs_subvolume_backup_autocomplete
bl_filesystem_btrfs_subvolume_backup_autocomplete() {
    local -r __documentation__='
        Autocompletion function for `bl.filesystem.subvolume_backup`.
    '
    local -r last_complete_argument="${COMP_WORDS[${COMP_CWORD}-1]}"
    local -r current_argument="${COMP_WORDS[-1]}"
    if [[ $COMP_CWORD == 1 ]]; then
        read -r -a COMPREPLY <<< "$(
            compgen -W 'create delete list' -- "$current_argument")"
    elif \
        (( UID == 0 )) && \
        (( COMP_CWORD == 2 )) && \
        [ "$last_complete_argument" = delete ]
    then
        read -r -a COMPREPLY <<< "$(compgen -W "$(
            bl.filesystem.btrfs-subvolume-backup list | \
            cut --delimiter ' ' --field 9 | tr '\n' ' '
        )" -- "$current_argument")"
    fi
    return 0
}
complete -F bl_filesystem_btrfs_subvolume_backup_autocomplete bl_filesystem_btrfs_subvolume_backup
alias bl.filesystem.btrfs-subvolume-delete=bl_filesystem_btrfs_subvolume_delete
bl_filesystem_btrfs_subvolume_delete() {
    local -r __documentation__='
        Delete a subvolume. Also deletes child subvolumes.

        >>> bl.filesystem.btrfs-subvolume-delete /root/__snapshot/backup_last; echo $?
        0
        >>> bl.filesystem.btrfs-subvolume-delete /root/__snapshot/foo; echo $?
        1
    '
    local -r volume="$1"
    local child
    bl.filesystem.btrfs-subvolume-set-read-only "$volume" false
    bl.filesystem.btrfs-get-child-volumes "$volume" | \
        while read -r child; do
            btrfs subvolume delete "$child"
        done
    btrfs subvolume delete "$volume"
}
## endregion
alias bl.filesystem.close-crypt-blockdevice=bl_filesystem_close_crypt_blockdevice
bl_filesystem_close_crypt_blockdevice() {
    local -r __documentation__='
        Mounts encrypted blockdevices as analyzable blockdevice.

        ```bash
            bl.filesystem.close-crypt-blockdevice test
        ```
    '
    sudo cryptsetup luksClose "$1"
}
alias bl.filesystem.create-partition-via-offset=bl_filesystem_create_partition_via_offset
bl_filesystem_create_partition_via_offset() {
    local -r __documentation__='
        Sets up a loop device for the partition with given label or uuid on
        given device and prints it. The loop device covers exactly the
        partition, so writes cannot reach other partitions.

        >>> local -r image_path="$(bl_filesystem_bl_doctest_mktemp)"
        >>> truncate --size 20M "$image_path"
        >>> printf "label: gpt\nstart=2048, size=8192, name=boot\nstart=10240, size=8192, name=system\nstart=18432, size=8192, name=system-backup\n" | \
        >>>     sfdisk --quiet "$image_path"
        >>> losetup() {
        >>>     if [ "$1" = --find ]; then
        >>>         echo /dev/loop7
        >>>     else
        >>>         echo losetup "$@" 1>&2
        >>>     fi
        >>> }
        >>> bl.filesystem.create-partition-via-offset "$image_path" system \
        >>>     2>&1 | sed "s:${image_path}:IMAGE:"
        losetup --offset 5242880 --sizelimit 4194304 /dev/loop7 IMAGE
        /dev/loop7

        >>> local -r image_path="$(bl_filesystem_bl_doctest_mktemp)"
        >>> truncate --size 20M "$image_path"
        >>> printf "label: gpt\nstart=2048, size=8192, name=boot\n" | \
        >>>     sfdisk --quiet "$image_path"
        >>> bl.filesystem.create-partition-via-offset "$image_path" missing \
        >>>     &>/dev/null; echo $?
        +bl.doctest.multiline_ellipsis
        ...
        1

        Labels have to match exactly and must be unique:

        >>> local -r image_path="$(bl_filesystem_bl_doctest_mktemp)"
        >>> truncate --size 20M "$image_path"
        >>> printf "label: gpt\nstart=2048, size=8192, name=\"my system\"\nstart=10240, size=8192, name=\"my system\"\n" | \
        >>>     sfdisk --quiet "$image_path"
        >>> bl.filesystem.create-partition-via-offset "$image_path" "my" \
        >>>     &>/dev/null; echo $?
        >>> bl.filesystem.create-partition-via-offset "$image_path" "my system" \
        >>>     &>/dev/null; echo $?
        +bl.doctest.multiline_ellipsis
        ...
        1
        ...
        1
    '
    local -r device="$1"
    local -r name_or_uuid="$2"
    # NOTE: partx (libblkid) always reports start and size in 512-byte
    # sectors independently of the logical sector size of given device.
    local -ir sector_size=512
    # NOTE: partx's NAME field corresponds to partition labels.
    local -r partition_info="$(
        partx \
            --noheadings \
            --output START,SECTORS,NAME,UUID \
            --raw \
            "$device" \
                2>/dev/null | \
                    while read -r start sectors name uuid; do
                        # NOTE: Raw output hex encodes unsafe characters
                        # (e.g. spaces as "\x20").
                        if [[
                            "$(printf '%b' "$name")" == "$name_or_uuid" ||
                            "$uuid" == "$name_or_uuid"
                        ]]; then
                            echo "$start $sectors"
                        fi
                    done
    )"
    if [ "$partition_info" = '' ]; then
        bl.logging.error-exception \
            "Could not find partition with label/uuid \"$name_or_uuid\" on device \"$device\"."
        return 1
    fi
    if [[ "$partition_info" == *$'\n'* ]]; then
        bl.logging.error-exception \
            "Multiple partitions with label/uuid \"$name_or_uuid\" found on device \"$device\"."
        return 1
    fi
    local -ir offset_sectors="${partition_info%% *}"
    local -ir number_of_sectors="${partition_info##* }"
    local -r loop_device="$(losetup --find)"
    if [ "$loop_device" = '' ]; then
        bl.logging.error-exception No free loop device available.
        return 1
    fi
    losetup \
        --offset "$(( offset_sectors * sector_size ))" \
        --sizelimit "$(( number_of_sectors * sector_size ))" \
        "$loop_device" \
        "$device" || \
            return $?
    echo "$loop_device"
}
alias bl.filesystem.find-block-device=bl_filesystem_find_block_device
bl_filesystem_find_block_device() {
    local -r __documentation__='
        >>> bl.filesystem.find-block-device "boot_partition"
        /dev/sdb1

        >>> bl.filesystem.find-block-device "boot_partition" /dev/sda
        /dev/sda2

        >>> bl.filesystem.find-block-device "discoverable by blkid"
        /dev/sda2

        >>> bl.filesystem.find-block-device "_partition"
        /dev/sdb1 /dev/sdb2

        >>> bl.filesystem.find-block-device "not matching anything" || echo not found
        not found

        >>> bl.filesystem.find-block-device "" || echo not found
        not found
    '
    local -r partition_pattern="$1"
    local -r device="${2-}"
    [ "$partition_pattern" = '' ] && \
        return 1
    bl_filesystem_find_block_device_simple() {
        local device_info
        # NOTE: We should ensure that we do not set an argument if the variable
        # "$device" is empty or not set.
        lsblk \
            --noheadings \
            --list \
            --paths \
            --output NAME,TYPE,LABEL,PARTLABEL,UUID,PARTUUID \
            ${device:+"$device"} | \
                sort --unique | \
                    while read -r device_info; do
                        local current_device
                        current_device="$(
                            echo "$device_info" | \
                                cut --delimiter ' ' --fields 1)"
                        if [[ "$device_info" = *"$partition_pattern"* ]]; then
                            echo "$current_device"
                        fi
                    done
    }
    bl_filesystem_find_block_device_deep() {
        local device_info
        # NOTE: We should ensure that we do not set an argument if the variable
        # "$device" is empty or not set.
        lsblk \
            --noheadings \
            --list \
            --paths \
            --output NAME \
            ${device:+"$device"} | \
                sort --unique | \
                    cut --delimiter ' ' --fields 1 | \
                        while read -r current_device; do
                            blkid --probe --output value "$current_device" | \
                                while read -r device_info; do
                                    if [[ "$device_info" = *"${partition_pattern}"* ]]; then
                                        echo "$current_device"
                                    fi
                                done
                        done
    }
    # NOTE: Using "mapfile -t" is not appreciate here, because needed process
    # subsition wouldn't be supported by dash.
    # shellcheck disable=SC2207
    local -a candidates=($(bl_filesystem_find_block_device_simple))
    if (( ${#candidates[@]} == 0 )); then
        # shellcheck disable=SC2207
        candidates=($(bl_filesystem_find_block_device_deep))
    fi
    (( ${#candidates[@]} == 0 )) && \
        return 1
    if (( ${#candidates[@]} != 1 )); then
        echo "${candidates[@]}"
        return 1
    fi
    echo "${candidates[0]}"
}
## region file links
alias bl.filesystem.find-hardlinks=bl_filesystem_find_hardlinks
bl_filesystem_find_hardlinks() {
    local -r __documentation__='
        Finds same files as given file (hardlinks).

        ```bash
            bl.filesystem.find-hardlinks /home/user/test.txt
        ```
    '
    sudo find / -samefile "$1" 2>/dev/null
}
alias bl.filesystem.show-symbolic-links=bl_filesystem_show_symbolic_links
bl_filesystem_show_symbolic_links() {
    local -r __documentation__='
        Shows symbolic links in current directory if no argument is provided or
        in given location and their subdirectories (recursive).

        ```bash
            bl.filesystem.show-symbolic-links
        ```

        ```bash
            bl.filesystem.show-symbolic-links /home
        ```

        >>> local directory_path="$(bl_filesystem_bl_doctest_mktemp --directory)"
        >>> touch "${directory_path}/target"
        >>> ln --symbolic target "${directory_path}/link"
        >>> mkdir "${directory_path}/sub"
        >>> ln --symbolic ../target "${directory_path}/sub/link"
        >>> bl.filesystem.show-symbolic-links "$directory_path" | \
        >>>     sed "s:${directory_path}/::" | \
        >>>         sort
        link -> target
        sub/link -> ../target

        >>> cd "$(bl_filesystem_bl_doctest_mktemp --directory)"
        >>> ln --symbolic target link
        >>> bl.filesystem.show-symbolic-links
        ./link -> target
    '
    local element
    command find "${1:-.}" -type l -print0 | while IFS= read -r -d '' element
    do
        echo "${element} -> $(readlink "$element")"
    done
}
## endregion
alias bl.filesystem.make-crypt-blockdevice=bl_filesystem_make_crypt_blockdevice
bl_filesystem_make_crypt_blockdevice() {
    local -r __documentation__='
        Creates encrypted blockdevices.

        ```bash
            bl.filesystem.make-crypt-blockdevice /dev/sda
        ```
    '
    sudo cryptsetup \
        -v \
        --cipher aes-xts-plain64 \
        --hash sha512 \
        --iter-time 5000 \
        --key-size 512 \
        --use-random luksFormat \
        "$@"
}
alias bl.filesystem.make-uefi-boot-entry=bl_filesystem_make_uefi_boot_entry
bl_filesystem_make_uefi_boot_entry() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Creates an uefi boot entry.

        ```bash
            bl.filesystem.make-uefi-boot-entry archLinux
        ```

        ```bash
            bl.filesystem.make-uefi-boot-entry archLinuxFallback
        ```

        ```bash
            bl.filesystem.make-uefi-boot-entry \
                archLinuxLTSFallback \
                vmlinuz-linux-lts
        ```
    '
    local -r kernel_parameter_file_path="${BL_GLOBALS_CONFIGURATION_PATH}linux/kernel/${1}CommandLine"
    local kernel=vmlinuz-linux
    if [[ "$2" ]]; then
        kernel="$2"
    fi
    if [ -f "$kernel_parameter_file_path" ]; then
        local command="sudo efibootmgr --verbose --create --disk /dev/sda --part 1 -l \"\\${kernel}\" --label \"$1\" --unicode \"$(cat "$kernel_parameter_file_path")\""
        bl.logging.info "Create boot entry \"$1\" with command \"${command}\"."
        eval "$command"
        return $?
    fi
    bl.logging.error-exception \
        "Error: file \"${kernel_parameter_file_path}\" doesn't exists."
}
alias bl.filesystem.open-crypt-blockdevice=bl_filesystem_open_crypt_blockdevice
bl_filesystem_open_crypt_blockdevice() {
    local -r __documentation__='
        Mounts encrypted blockdevices as analyzable blockdevice.

        ```bash
            bl.filesystem.open-crypt-blockdevice /dev/sdb test
        ```
    '
    sudo cryptsetup luksOpen "$@"
}
alias bl.filesystem.overlay-location=bl_filesystem_overlay_location
bl_filesystem_overlay_location() {
    local -r __documentation__='
        Mounts an overlay over given location. This could be useful if we have a
        read only system caused by physical reasons.

        ```bash
            bl.filesystem.overlay-location /usr/bin/
        ```
    '
    mkdir --parents /tmp/overlayfsDifferences
    mount --types overlayfs --options \
        lowerdir="$1",upperdir='/tmp/overlayDifferences' overlayfs "$1"
}
alias bl.filesystem.repair=bl_filesystem_repair
bl_filesystem_repair() {
    local -r __documentation__='
        Finds filesystem errors on linux based filesystem and repairs them.

        ```bash
            bl.filesystem.repair /dev/mmcblk0p2
        ```
    '
    local target=/dev/mmcblk0
    if [[ "$1" ]]; then
        target="$1"
    fi
    sudo badblocks "$target"
    sudo fsck -a "$target"
}
alias bl.filesystem.set-maximum-user-watches=bl_filesystem_set_maximum_user_watches
bl_filesystem_set_maximum_user_watches() {
    local -r __documentation__='
        Sets the maximum number of concurrent allowed file observations via
        inotify.

        ```bash
            bl.filesystem.set-maximum-user-watches 500000
        ```
    '
    echo "$1" | \
        sudo tee /proc/sys/fs/inotify/max_user_watches
}
alias bl.filesystem.write-blockdevice-to-image=bl_filesystem_write_blockdevice_to_image
bl_filesystem_write_blockdevice_to_image() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Writes a given backup from given blockdevice.

        ```bash
            bl.filesystem.write-blockdevice-to-image \
                /dev/mmcblk0 \
                /data/private/backup/image.img
        ```
    '
    local source=/dev/mmcblk0
    if [[ "$1" ]]; then
        source="$1"
    fi
    local target="${BL_GLOBALS_DATA_PATH}private/backup/backup-sd-card.img"
    if [[ "$2" ]]; then
        target="$2"
    fi
    sudo dd bs=4M conv=fdatasync if="$source" of="$target" status=progress
}
alias bl.filesystem.write-image-to-blockdevice=bl_filesystem_write_image_to_blockdevice
bl_filesystem_write_image_to_blockdevice() {
    # shellcheck disable=SC1004
    local -r __documentation__='
        Writes a given image to given blockdevice.

        ```bash
            bl.filesystem.write-image-to-blockdevice \
                /data/private/backup/image.img \
                /dev/mmcblk0
        ```
    '
    # shellcheck disable=SC2125
    local source="${BL_GLOBALS_DATA_PATH}temp/image/"*.img
    if [[ "$1" ]]; then
        source="$1"
    fi
    local target=/dev/mmcblk0
    if [[ "$2" ]]; then
        target="$2"
    fi
    sudo dd bs=4M conv=fdatasync if="$source" of="$target" status=progress
}
# endregion
# region vim modline
# vim: set tabstop=4 shiftwidth=4 expandtab:
# vim: foldmethod=marker foldmarker=region,endregion:
# endregion
