#!/usr/bin/env python3
"""Baixa os 9 modelos 3D OpenGame GCD e as 10 animações Mixamo para assets/."""
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = {
    "assets/models/hosts/julian-ashworth.glb": "https://characters.opengame.io/p/julian-ashworth.51ea5916a74f60ba.glb?via=api",
    "assets/models/hosts/rodrigo-espinosa.glb": "https://characters.opengame.io/p/rodrigo-espinosa.551ab9fe7df6d511.glb?via=api",
    "assets/models/hosts/kojo-asante.glb": "https://characters.opengame.io/p/kojo-asante.9f8ef47acb6127f5.glb?via=api",
    "assets/models/contestants/rowan-abernathy.glb": "https://characters.opengame.io/p/rowan-abernathy.d213731f3554b425.glb?via=api",
    "assets/models/contestants/bo-liang.glb": "https://characters.opengame.io/p/bo-liang.60f3e48928fc1ba3.glb?via=api",
    "assets/models/contestants/freja-madsen.glb": "https://characters.opengame.io/p/freja-madsen.5bdd54531575b24b.glb?via=api",
    "assets/models/contestants/twiglet-sproutwood.glb": "https://characters.opengame.io/p/twiglet-sproutwood.36225819d1eeceb5.glb?via=api",
    "assets/models/contestants/kavya-joshi.glb": "https://characters.opengame.io/p/kavya-joshi.73bb2690f65e1992.glb?via=api",
    "assets/models/contestants/amara-wanjiku.glb": "https://characters.opengame.io/p/amara-wanjiku.69a410a666600e77.glb?via=api",
    "assets/models/contestants/zoraida-juarez.glb": "https://characters.opengame.io/p/zoraida-juarez.3ba6ce75646ecf1b.glb?via=api",
    "assets/models/contestants/rafaela-iglesias.glb": "https://characters.opengame.io/p/rafaela-iglesias.5dcd12f0a8064cad.glb?via=api",
    "assets/models/contestants/pia-barbarigo.glb": "https://characters.opengame.io/p/pia-barbarigo.04dc55e913d03125.glb?via=api",
    "assets/animations/breathing_idle.glb": "https://characters.opengame.io/a/breathing_idle.f5a519d8f340e369.glb?via=api",
    "assets/animations/happy_walk.glb": "https://characters.opengame.io/a/happy_walk.69f922d8e13dc99a.glb?via=api",
    "assets/animations/sad_walk.glb": "https://characters.opengame.io/a/sad_walk.210ac9632483e608.glb?via=api",
    "assets/animations/two_hand_wave.glb": "https://characters.opengame.io/a/two_hand_wave.a90a794cd2caff28.glb?via=api",
    "assets/animations/pointing_forward.glb": "https://characters.opengame.io/a/pointing_forward.2f31411d09d9e654.glb?via=api",
    "assets/animations/clapping.glb": "https://characters.opengame.io/a/clapping.44e31b308834305a.glb?via=api",
    "assets/animations/cheering.glb": "https://characters.opengame.io/a/cheering.52c2d652cb7aa98b.glb?via=api",
    "assets/animations/victory.glb": "https://characters.opengame.io/a/victory.aadb6bb32dd978de.glb?via=api",
    "assets/animations/defeated.glb": "https://characters.opengame.io/a/defeated.1dcfa6b686a0eb57.glb?via=api",
    "assets/animations/formal_bow.glb": "https://characters.opengame.io/a/formal_bow.517cc198bc7b96fa.glb?via=api",
}

def main() -> None:
    for rel, url in ASSETS.items():
        dst = ROOT / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        if dst.exists() and dst.stat().st_size > 1000:
            continue
        print(f"Baixando {rel}...")
        subprocess.run(["curl", "-fSL", "-o", str(dst), url], check=True)
    print("Todos os 22 assets OpenGame GCD prontos!")

if __name__ == "__main__":
    main()
