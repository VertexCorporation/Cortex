#!/usr/bin/env python3
"""Run from the Cortex checkout. Requires Python 3 and a C++17 compiler."""
import subprocess, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]
android = root / "android/app/src/main/kotlin/com/vertex/cortex"
activity = (android / "MainActivity.kt").read_text().split('voiceBackgroundChannel?.setMethodCallHandler')[1].split('"stop" ->')[0]
service = (android / "VoiceForegroundService.kt").read_text().split('override fun onStartCommand')[1].split('override fun onBind')[0]
voice = (root / "lib/chat/services/voice.dart").read_text()
assert 'Lifecycle.State.STARTED' in activity
for block, call in [(activity,'startForegroundService(intent)'),(service,'ServiceCompat.startForeground(')]:
    assert block.index('RECORD_AUDIO') < block.index('try {') < block.index(call)
    for error in ['SecurityException','IllegalStateException']:
        assert block.index(call) < block.index(': '+error+')')
assert 'stopSelfResult(startId)' in service and 'notifyVoiceStopRequested()' in service
assert voice.count('await _backgroundService.start()') == 1
assert voice.index('final started = await _restartEngine(gen)') < voice.index('if (started && gen == _activeGeneration && _foregroundGeneration != gen)') < voice.index('await _backgroundService.start()')
print("Voice source checks passed (no Android runtime)")
src = (root / "android/llama/src/main/cpp/llama-android.cpp").read_text()
code = src[src.index('const auto limit = llama_n_batch(context);'):].split('return static_cast<jint>(tokens_list.size());')[0]+'return static_cast<jint>(tokens_list.size());'
stub = r"""
#include <cassert>
#include <vector>
#include <cstddef>
using jint=int;
#define LOGe(...) ((void)0)
struct Batch{int n_tokens=0;};
int expected, decodes, maximum, capacity, last, failure, contextSize;
bool g_stop_requested;
unsigned llama_n_batch(int){return maximum;}
unsigned llama_n_ctx(int){return contextSize;}
void common_batch_clear(Batch &b){b.n_tokens=0;}
void common_batch_add(Batch &b,int,int i,std::vector<int>,bool logits){
  assert(i==expected++ && b.n_tokens<capacity && b.n_tokens<maximum);
  ++b.n_tokens;
  if(logits){assert(last==-1);last=i;}
}
int llama_decode(int,Batch){return ++decodes==failure;}
int init(Batch *batch,int n_len,std::vector<int> tokens_list){
  int context=0;
""" + code + r"""
}
int main(){
 int cases=0;
 for(int size:{0,1,2,3,4,5,7,8,9,16,4097})
 for(int cap:{4,8,16})
 for(int ctx:{4,8,32})
 for(int limit:{0,1,3,16})
 for(int fail:{0,1,2})
 for(bool cancelled:{false,true}){
  Batch b;
  last=-1;expected=decodes=0;failure=fail;maximum=limit;
  capacity=cap;contextSize=ctx;g_stop_requested=cancelled;
  int n=init(&b,cap,std::vector<int>(size));
  bool valid=size && size<cap && size<ctx && limit && !cancelled;
  if(valid && (!fail || fail>(size+limit-1)/limit)){
    assert(n==size && expected==size && last==size-1);
    assert(decodes==(size+limit-1)/limit);
  }else assert(n==0 && !b.n_tokens);
  ++cases;
 }
 return cases==2376 ? 0:1;
}
"""
with tempfile.TemporaryDirectory() as tmp:
    binary = Path(tmp) / "test"
    subprocess.run(["g++","-std=c++17","-fsanitize=undefined","-fno-sanitize-recover=all","-x","c++","-","-o",str(binary)],input=stub,text=True,check=True)
    subprocess.run([str(binary)],check=True)
print("2376 prompt boundary cases passed with simulated llama calls")
