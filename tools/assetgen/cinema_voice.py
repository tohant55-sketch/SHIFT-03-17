"""Generate individual camera cues. Offline inference only, no runtime TTS."""
import json,sys,tempfile,wave,subprocess
from pathlib import Path
import onnxruntime as ort
ort.disable_telemetry_events()
from piper_tts import PiperVoice,SynthesisConfig
root=Path(__file__).resolve().parents[2]/'game'
out=root/'assets/cinema'
out.mkdir(exist_ok=True)
scenes={
'intro':[
('yard','denis','Семнадцатая, приём. Снегоход ушёл. До утра ты там один.',.99),
('tower','dmitri','Десять лет назад с этой вышки отец передал последнюю сводку.',1.08),
('desk','dmitri','Потом в эфире целых семь минут было слышно, как он точит карандаш.',1.03),
('hall','dmitri','Его вещи прислали в мае. В кармане куртки был ключ от архива.',1.06),
('clock','natasha','Максим? Если ты это слышишь... не говори в микрофон, как тебя зовут.',1.08),
('board','dmitri','Откуда она знает моё имя? Я ведь ещё не включал приёмник.',1.06)],
'outage':[
('clock','natasha','Саша, посмотри на часы. Опять три семнадцать.',1.04),
('hall','denis','Я вытащил вилку из розетки. Лента всё равно крутится.',1.05),
('bench','denis','Запасной предохранитель на верстаке. Схема под крышкой щита.',1.02)],
'archive':[
('shelf','natasha','Я пересчитала голоса. Нас в комнате трое. А дышат четверо.',1.08),
('desk','denis','Лена, я понял. Четвёртый голос появляется, когда мы отвечаем.',1.05),
('tower','natasha','Оставь дорожку пустой. Пускай хоть раз запишет тишину.',1.07)],
'leave':[
('desk','dmitri','Передатчик отключён. Ключ я оставил под журналом.',1.04),
('dawn','dmitri','На рассвете меня забрали. В дороге я впервые за эту ночь уснул.',1.08),
('board','natasha','Февраль. Тридцать шестой год. В журнале появилась новая строка.',1.09),
('clock','denis','Сынок, ты забыл карандаш.',1.12)],
'answer':[
('desk','dmitri','Семнадцатая на связи. Оператор Максим Соколов. Приём.',1.01),
('hall','dmitri','На другом конце кто-то подвинул стул. Я услышал свой вдох.',1.08),
('yard','denis','Семнадцатая, приём. Снегоход ушёл. До утра ты там один.',.99),
('board','dmitri','Двадцать три ноль ноль. Смену принял. Сколько раз я уже это говорил?',1.12)],
'0317':[
('shelf','dmitri','Три подписи. Четыре голоса. Четвёртый принадлежит станции.',1.07),
('desk','dmitri','Я нажал на запись и не сказал ни слова.',1.10),
('clock','natasha','Саша... минутная стрелка сдвинулась.',1.11),
('dawn','denis','Макс, я дома. На этот раз я успел на последний автобус.',1.10),
('tower','dmitri','В семь утра пошёл снег. Впервые за десять лет сводка оказалась неверной.',1.07)]}
data={}
for person in ['denis','natasha','dmitri']:
 v=PiperVoice.load(Path(sys.argv[1])/(person+'.onnx'))
 for key,lines in scenes.items():
  for i,(shot,who,text,rate) in enumerate(lines):
   if who!=person:continue
   name=key+'_'+str(i)
   with tempfile.TemporaryDirectory() as temp:
    raw=Path(temp)/'line.wav'
    with wave.open(str(raw),'wb') as w:v.synthesize_wav(text,w,SynthesisConfig(length_scale=rate,noise_scale=.52,noise_w_scale=.36,sentence_silence=.24))
    filt='highpass=f=78,lowpass=f=9300' if who=='dmitri' else 'highpass=f=140,lowpass=f=5200'
    subprocess.run(['ffmpeg','-v','error','-y','-i',str(raw),'-af',filt+',acompressor=threshold=-19dB:ratio=2:attack=12:release=120,volume=1.45,alimiter=limit=0.82,apad=pad_dur=.25'.replace('=.25','=0.25'),'-c:a','libvorbis','-q:a','5',str(out/(name+'.ogg'))],check=True)
    print(name,flush=True)
for k,lines in scenes.items():data[k]=[dict(shot=shot,speaker={'denis':'Эфир','natasha':'Волкова','dmitri':'Максим'}[who],text=text,clip=k+'_'+str(i)) for i,(shot,who,text,rate) in enumerate(lines)]
(root/'data/cinema.json').write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n')
