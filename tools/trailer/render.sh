# usage: render.sh shot...
S=/tmp/claude-0/s/345595177370/scratchpad; cd /home/user/fatebound
for n in "$@"; do
  d=$S/mv$n; rm -rf $d; mkdir -p $d
  xvfb-run -a -s "-screen 0 1280x720x24" $S/gd/Godot_v4.8-stable_linux.x86_64 --path . --resolution 1280x720 --fixed-fps 24 --write-movie $d/f.png --script $S/trailer.gd -- $n > $S/mv$n.log 2>&1
  a=$(grep -oP '^START \K\d+' $S/mv$n.log); ls $d/*.png | sort | tail -n +$((a+1)) > $d/list; 
  c=$(($(grep -oP '^END \K\d+' $S/mv$n.log)-a)); w=$(ls $d/*.wav)
  first=$(basename $(head -1 $d/list) .png | tr -dc 0-9)
  ffmpeg -v error -y -framerate 24 -start_number $((10#$first)) -i "$d/f%08d.png" -ss $(python3 -c "print($a/24)") -i $w -frames:v $c -c:v libx264 -crf 14 -preset medium -pix_fmt yuv420p -c:a pcm_s16le -shortest $S/cut$n.mov && rm -rf $d
  echo "done $n $c"
done
