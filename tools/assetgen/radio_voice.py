"""Generate Russian neural voice lines using Piper 1.5+ (three licensed models).

Usage: PYTHONPATH=<installed piper-tts> python tools/assetgen/radio_voice.py /path/to/voices
Model directory contains dmitri.onnx, denis.onnx, natasha.onnx and corresponding .onnx.json.
The local models are intentionally not distributed with the game; generated OGG files are.
"""
from pathlib import Path
import tempfile, subprocess, sys, json, wave
from piper_tts import PiperVoice, SynthesisConfig
root=Path(__file__).resolve().parents[2]/"game"
out=root/"assets/audio/voice"
models=Path(sys.argv[1])
# Each line: clip id, dialogue (speaker, text, pacing), filter mode.
clips={
"r_part3_maxim":[("dmitri","Максим, не выходи из комнаты. Я знаю, что ты уже видел меня.",1.02)],
"drama_dispatch":[("denis","Метеостанция семнадцать, приём. Максим, это диспетчер. Проверь генератор и три наружных прибора. Сводку оставь на терминале. До утра связь по этому каналу.",1.04)],
"drama_intercept":[("natasha","Александр?.. Ты слышишь? На резервной частоте кто-то повторяет наши слова. Я не включала запись. Александр, ответь.",1.03)],
"drama_door":[("dmitri","Максим. Не открывай входную дверь. Если услышишь стук, не проверяй, кто там. Просто отойди от окна.",1.09)],
"drama_restore":[("denis","Семнадцатая, связь восстановлена. Странно... У меня в журнале уже есть отчёт от твоего имени. Но ты ещё не отправил его. Проверь архив.",1.0)],
"drama_duplicate":[("natasha","Если это сообщение дошло до тебя, сравни сегодняшний отчёт с прошлым. Не называй своё имя в эфире. Мы уже однажды ошиблись.",1.05)],
"archive_tape_a":[("natasha","Ноль тридцать. Ветер утих. Давление не меняется. Громов, проверь резервный канал.",1.0),("denis","Слышу повтор нашего утреннего разговора. Но запись ещё не сделана.",1.03)],
"archive_tape_c":[("denis","Три семнадцать. Свет погас. На всех трёх частотах один и тот же голос.",1.02),("natasha","Выключи передатчик.",0.93),("denis","Он говорит... моими словами. Раньше меня!",1.05)],
"archive_tape_b":[("dmitri","Максим, открой. Мы закончили смену.",1.06),("natasha","Если он снова выйдет на связь, не отвечайте.",1.05)],
}
voices={name:PiperVoice.load(models/(name+".onnx")) for name in ["dmitri","denis","natasha"]}
out.mkdir(parents=True,exist_ok=True)
durations={}
with tempfile.TemporaryDirectory() as d:
 d=Path(d)
 for id,lines in clips.items():
  parts=[]
  for i,(voice,text,pace) in enumerate(lines):
   p=d/f"part{i}.wav"
   with wave.open(str(p),"wb") as w:voices[voice].synthesize_wav(text,w,SynthesisConfig(length_scale=pace,noise_scale=.54,noise_w_scale=.38,sentence_silence=.28))
   parts.append(p)
  raw=d/"combined.wav"
  with wave.open(str(raw),"wb") as w:
   w.setparams((1,2,22050,0,"NONE","not compressed"))
   w.writeframes(bytes(int(.12*22050)*2))
   for j,part in enumerate(parts):
    with wave.open(str(part),"rb") as r:w.writeframes(r.readframes(r.getnframes()))
    w.writeframes(bytes(int((.36 if j<len(parts)-1 else .20)*22050)*2))
  with wave.open(str(raw),"rb") as f:secs=f.getnframes()/f.getframerate()
  # Protect the original scripted blackout timing (6 seconds). Never cut speech.
  tempo=max(1.,secs/5.78) if id=="r_part3_maxim" else 1.
  filter=f"atempo={tempo:.4f},highpass=f=125,lowpass=f=5100,acompressor=threshold=-20dB:ratio=2.1:attack=14:release=110,volume=1.55,alimiter=limit=0.82"
  if id.startswith("archive_"):filter="highpass=f=85,lowpass=f=6700,acompressor=threshold=-20dB:ratio=2.0:attack=15:release=120,volume=1.45,alimiter=limit=0.82"
  dst=out/(id+".ogg")
  subprocess.run(["ffmpeg","-v","error","-y","-i",str(raw),"-af",filter,"-c:a","libvorbis","-q:a","5",str(dst)],check=True)
  duration=float(subprocess.check_output(["ffprobe","-v","error","-show_entries","format=duration","-of","csv=p=0",str(dst)]).decode().strip())
  durations[id]=round(duration,3);print(id,durations[id],flush=True)
(out/"durations.json").write_text(json.dumps(durations,indent=2)+"\n")
