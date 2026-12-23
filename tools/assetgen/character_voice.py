"""Generate Maxim's in-world, dry Russian speech with Piper Dmitri (CC0 dataset).
Usage: PYTHONPATH=<Piper install> python tools/assetgen/character_voice.py <model-dir>
Keep narration separate from radio so the Unknown's familiar voice is intentional.
"""
import json, sys, tempfile, subprocess, wave
from pathlib import Path
from piper_tts import PiperVoice, SynthesisConfig
ROOT=Path(__file__).resolve().parents[2]/"game"
OUT=ROOT/"assets/audio/voice/player"
OUT.mkdir(parents=True,exist_ok=True)
model=Path(sys.argv[1])/"dmitri.onnx"
voice=PiperVoice.load(model)
# (id, chapter, required flag, text, speaking rate). Empty flag: chapter entrance.
lines=[
("arrival","intro","","Так... Ночная смена. Сначала график дежурств, потом генератор. И лучше запомнить, где выход.",1.05),
("board","intro","examined:doc_duty_board","График на месте. Теперь проверю генератор. Он в другом конце коридора.",1.04),
("gen","intro","examined:doc_genset","С генератором всё понятно. Осталось свериться с инструкцией на стенде.",1.04),
("signal","part1","","Слышал что-то в эфире. Попробую другую частоту. Радиорубка должна быть рядом.",1.03),
("docs","part2","","Этот голос... будто знакомый. Надо найти записи старой смены. Начну с жилого блока и журнала в радиорубке.",1.07),
("photo","part2","examined:doc_photo","Подождите... На снимке четверо. Почему четвёртое имя зачёркнуто?",1.10),
("locker","part2","examined:doc_locker_note","Три семнадцать. Почему именно это время?",1.10),
("blackout","part3","blackout_part3","Чёрт. Питание пропало. Спокойно, Максим. Фонарь... и к щиту в генераторной.",1.12),
("restored","finale","","Свет вернулся. Теперь нужно разобраться, что случилось с прошлой сменой.",1.08),
("cipher","finale","read:case_signal","В перехвате только первые цифры. Продолжение должно быть на наружном посту, возле вышки.",1.06),
("weather","finale","weather_report_sent","Сводка сохранена. Но... здесь уже есть такой же отчёт. Как это возможно?",1.12),
("archive","finale","archive_cipher_solved","Шкаф открыт. Нужно прослушать записи и восстановить порядок событий.",1.04),
("sequence","finale","archive_order_solved","Теперь всё сходится. Осталось решить, что делать с передатчиком.",1.08),
]
data=[]
with tempfile.TemporaryDirectory() as td:
 for id,chapter,flag,line,rate in lines:
  raw=Path(td)/"dry.wav"
  with wave.open(str(raw),"wb") as w:
   voice.synthesize_wav(line,w,SynthesisConfig(length_scale=rate,noise_scale=.54,noise_w_scale=.40,sentence_silence=.27))
  dst=OUT/(id+".ogg")
  # Wide-band, no radio filtering. Gentle dynamics, consonant clarity and short tail.
  af="highpass=f=75,lowpass=f=9500,acompressor=threshold=-19dB:ratio=2:attack=15:release=100,volume=1.35,alimiter=limit=0.83,apad=pad_dur=0.16"
  subprocess.run(["ffmpeg","-v","error","-y","-i",str(raw),"-af",af,"-c:a","libvorbis","-q:a","5",str(dst)],check=True)
  duration=float(subprocess.check_output(["ffprobe","-v","error","-show_entries","format=duration","-of","csv=p=0",str(dst)]))
  data.append(dict(id=id,chapter=chapter,flag=flag,text=line,audio="res://assets/audio/voice/player/"+id+".ogg",duration=round(duration+.2,3)))
  print(id,round(duration,2),flush=True)
(ROOT/"data/player_voice.json").write_text(json.dumps(data,ensure_ascii=False,indent=2)+"\n")
