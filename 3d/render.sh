#!/bin/sh
# Export the printed parts, build the SolidCraft assembly and render the README
# images. Needs solidcraft-cli on the PATH, or set SOLIDCRAFT_CLI.
#
#   ./render.sh         export *.stl, build assembly.sc from assembly.json,
#                       render docs/img
#   ./render.sh --pcb   first re-export the PCB STEP models from KiCad
#                       (needs kicad-cli, KiCad 9+, or set KICAD_CLI)
set -e
cd "$(dirname "$0")"

SOLIDCRAFT_CLI=${SOLIDCRAFT_CLI:-solidcraft-cli}

if [ "$1" = "--pcb" ]; then
    KICAD_CLI=${KICAD_CLI:-kicad-cli}
    MODELS=${KICAD_3DMODELS:-$(dirname "$(command -v "$KICAD_CLI")")/../SharedSupport/3dmodels}
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    # The footprints reference the KiCad 8 .wrl models, only the .step files ship
    # with current versions: point the board copy at those.
    sed -e "s#\${KICAD8_3DMODEL_DIR}#$MODELS#g" -e 's#\.wrl"#.step"#g' \
        ../pcb/carrier/carrier.kicad_pcb > "$tmp/carrier.kicad_pcb"

    # KiCad page coordinates: assembly.json places the boards from these origins
    "$KICAD_CLI" pcb export step -f -o carrier.step "$tmp/carrier.kicad_pcb"
    "$KICAD_CLI" pcb export step -f --board-only -o mounting_arm.step ../pcb/mounting_arm/mounting_arm.kicad_pcb
fi

# Print-ready STLs, each part lying on its print face
for part in corner dut_mount; do
    echo "[{\"command\":\"file.export\",\"params\":{\"path\":\"$part.stl\",\"lay_on_print_faces\":true,\"chord\":0.05}}]" |
        "$SOLIDCRAFT_CLI" run - --in "$part.sc" --quiet
done

"$SOLIDCRAFT_CLI" run assembly.json --script-relative --save assembly.sc --quiet

img=../docs/img
shot() { name=$1; shift; "$SOLIDCRAFT_CLI" snapshot --in assembly.sc --out "$img/$name.png" --width 1600 --height 1200 --no-grid --no-axes --quality fine "$@" > /dev/null; }

shot assembly  --camera '{"target":[105,105,15],"yaw":-0.52,"pitch":0.6,"distance":290}'
shot bottom    --camera '{"target":[105,105,25],"yaw":-0.52,"pitch":-0.5,"distance":290}'
shot dut_mount --camera '{"target":[117.7,70,36],"yaw":-0.5,"pitch":0.45,"distance":75}'
shot top       --camera '{"target":[105.2,105.2,20],"yaw":0,"pitch":1.5707,"distance":2000,"fov":0.13}'
