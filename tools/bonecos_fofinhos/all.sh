set -e
R=/home/claude/xessencee20-cloud/show-do-buiu-3d; G=/tmp/godot/Godot_v4.4.1-stable_linux.x86_64; A="buiu windust essency juju nynxy remix fainho"
cd /tmp/f5; python3 ess.py; python3 make.py $A; python3 chair.py
python3 -c "
import cv2
for n in '$A'.split():cv2.imwrite(f'/tmp/proj2/assets/characters/{n}.jpg',cv2.imread(f'/tmp/f5/o_{n}.png'),[1,93])"
cd /tmp/proj2; timeout 300 $G --headless --path . --import >/dev/null 2>&1||true; timeout 200 $G --headless --path . --script /tmp/f5/save.gd -- $A 2>&1 | grep alt
cp assets/characters/*.jpg assets/characters/*.scn assets/characters/*.import $R/assets/characters/
