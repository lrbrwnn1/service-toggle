#!/bin/sh
# Lists installed systemd services for the config page's service picker.
# Output: one tab-separated line per unit:
#   scope  id  unitFileState  activeState  fragmentPath  description
# Template units (foo@.service) are skipped since they can't be toggled directly.

for scope in system user; do
    if [ "$scope" = user ]; then flag=--user; else flag=; fi

    units=$(systemctl $flag list-unit-files --type=service --no-legend --plain 2>/dev/null \
        | awk '$1 !~ /@\./ { print $1 }')
    [ -n "$units" ] || continue

    # shellcheck disable=SC2086
    systemctl $flag show -p Id,Description,UnitFileState,ActiveState,FragmentPath $units 2>/dev/null \
        | awk -v scope="$scope" '
            function flush() {
                # Aliases resolve to their target unit, so drop repeats
                if (p["Id"] != "" && !(p["Id"] in seen)) {
                    seen[p["Id"]] = 1
                    printf "%s\t%s\t%s\t%s\t%s\t%s\n", scope, p["Id"], p["UnitFileState"],
                        p["ActiveState"], p["FragmentPath"], p["Description"]
                }
                delete p
            }
            /^$/ { flush(); next }
            { i = index($0, "="); p[substr($0, 1, i - 1)] = substr($0, i + 1) }
            END { flush() }
        '
done
