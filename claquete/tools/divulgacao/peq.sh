# peq.sh entrada saida : cópia com menos de 10 MB
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $1); B=$(python3 -c "print(int(9.7*8e6/$D/1000-165))"); [ $B -gt 9000 ] && B=9000
P=/tmp/vv/s/p_$(basename $1); ffmpeg -v error -y -i $1 -c:v libx264 -preset medium -b:v ${B}k -pass 1 -passlogfile $P -an -f null /dev/null && ffmpeg -v error -y -i $1 -c:v libx264 -preset medium -b:v ${B}k -maxrate $((B*2))k -bufsize $((B*3))k -pass 2 -passlogfile $P -pix_fmt yuv420p -c:a aac -b:a 160k -movflags +faststart $2; ls -la $2
