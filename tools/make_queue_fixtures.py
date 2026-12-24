"""Offline authoring tool for expected jitter-buffer cases. Not used in builds.
Models the uploaded original MimicoInputQueue control flow; payloads are IDs.
"""
class Ref:
 def __init__(self):self.reset(0)
 def reset(self,s):
  self.ack=self.latest=self.last_sequence=s;self.pending=[];self.missing=self.rejected=self.duplicates=self.skipped=self.started=self.warmup=self.starved=0
 def submit(self,ss):
  if len(ss)>10:self.rejected+=1;return []
  accepted=[]
  for i,s in enumerate(ss):
   if s<0 or s>2147483647:self.rejected+=1
   elif s<=self.ack or s in self.pending:self.duplicates+=1
   elif s>self.ack+120:self.rejected+=1
   else:self.pending.append(s);self.latest=max(self.latest,s);accepted.append(i)
  return accepted
 def consume(self):
  if not self.started:
   if not self.pending:return [0,self.ack,self.last_sequence]
   if self.warmup<2:self.warmup+=1;return [0,self.ack,self.last_sequence]
   self.started=1
  if self.latest-self.ack>12 and self.pending:
   chosen=min(s for s in self.pending if s>=self.latest-2)
   self.skipped+=chosen-self.ack-1;self.ack=chosen-1
   self.pending=[s for s in self.pending if s>self.ack]
  nxt=self.ack+1
  if nxt in self.pending:
   self.last_sequence=nxt;self.pending.remove(nxt);self.ack=nxt;self.starved=0
   return [1,self.ack,self.last_sequence]
  self.missing+=1;self.starved+=1
  if self.pending or self.starved<=6:self.ack=nxt
  return [2 if self.starved<=6 else 3,self.ack,self.last_sequence]
def fixture():
 r=Ref(); rows=[]
 def add(m,a,out):
  props={k:getattr(r,k) for k in ['ack','missing','rejected','duplicates','skipped','latest','started','warmup','starved','last_sequence']}
  props['pending']=r.pending[:]
  rows.append(dict(method=m,args=a,expected=out,properties=props))
 def submit(s):add('submit_batch',[s],r.submit(s))
 def consume():add('consume',[],r.consume())
 def reset(s):r.reset(s);add('resume_from_checkpoint',[s],None)
 consume();submit([0,-1,1,1,121,3,2]);consume();consume();consume();consume();consume()
 for _ in range(10):consume()
 submit([r.ack+1,r.ack+25,r.ack+24]);consume();consume();consume()
 submit(list(range(100,111)));reset(100);consume();submit([104,103,101,103,102]);consume();consume()
 for _ in range(8):consume()
 reset(0)
 # Reordered and duplicated batches, dropped commands, and stalls.
 import random
 rng=random.Random(301)
 for step in range(1,81):
  if rng.random()>.3:
   candidates=[step, max(1,step-1),max(1,step-2)]
   rng.shuffle(candidates);submit(candidates)
  consume()
 return rows
if __name__=='__main__':
 import json
 print(json.dumps(fixture(),indent=2))
