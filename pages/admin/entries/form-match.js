// Matching what was read on an AvilonX loading form to what the club already
// has: the member ID must be a registered member and the ring one of that
// member's bonded birds. The digit reader gives the chances of 0–9 for every
// box, so the member (or ring) that fits all the boxes best is chosen. One
// unclear digit then no longer spoils the row.
const FLOOR=1e-4;                 // the least chance a digit is given
const MISSED=Math.log(.004);      // a digit skipped, or a box with something extra
const digitsOf=value=>String(value??'').replace(/\D/g,'');
const lettersOf=value=>String(value??'').toUpperCase().replace(/[^A-Z]/g,'');

// How well the written boxes (each {chances:[10]}) fit `digits` (a log chance;
// higher is better). leading(digit) is the cost of leaving out one of the
// candidate's first digits (for example a member's leading zeros, or a ring's
// year), or null when that is not allowed.
export function digitsScore(read,digits,leading=()=>null){
  const n=read.length,m=digits.length,D=Array.from({length:n+1},()=>new Array(m+1).fill(-Infinity));
  D[0][0]=0;
  for(let j=1;j<=m;j++){const cost=leading(digits[j-1]);if(cost===null)break;D[0][j]=D[0][j-1]+cost;}
  for(let i=1;i<=n;i++){
    const chances=read[i-1].chances||[];
    D[i][0]=D[i-1][0]+MISSED;
    for(let j=1;j<=m;j++){
      const fit=D[i-1][j-1]+Math.log(Math.max(FLOOR,chances[Number(digits[j-1])]||0));
      D[i][j]=Math.max(fit,D[i-1][j]+MISSED,D[i][j-1]+MISSED);
    }
  }
  return D[n][m];
}

// Letters read (Tesseract) against a ring's letters: one step per letter that differs.
export function lettersDistance(a,b){
  const D=Array.from({length:a.length+1},(_,i)=>[i,...new Array(b.length).fill(0)]);
  for(let j=1;j<=b.length;j++)D[0][j]=j;
  for(let i=1;i<=a.length;i++)for(let j=1;j<=b.length;j++)D[i][j]=Math.min(D[i-1][j]+1,D[i][j-1]+1,D[i-1][j-1]+(a[i-1]===b[j-1]?0:1));
  return D[a.length][b.length];
}

// The best candidate, if it is good enough and clearly better than the next.
// candidates: [{item, score}]; boxes: how many boxes were read.
export function pickBest(candidates,boxes){
  const sorted=candidates.filter(c=>Number.isFinite(c.score)).sort((a,b)=>b.score-a.score);
  const [best,second]=sorted;
  if(!best||!boxes)return null;
  if(best.score/boxes<Math.log(.2))return null;                    // fits poorly
  if(second&&best.score-second.score<Math.log(20))return null;      // two fit about as well
  return best;
}

const memberLeading=digit=>digit==='0'?Math.log(.6):null;
const ringLeading=()=>Math.log(.25);

// The ring letters the club uses (from its bonded birds and earlier entries).
export function knownPrefixes(rings){
  const out=new Set();for(const ring of rings||[]){const letters=lettersOf(ring);if(letters&&letters.length<=6)out.add(letters);}return out;
}
// Letters read → the club's prefix they almost certainly are (one letter off,
// and no other prefix as close), else the letters as read.
export function snapPrefix(letters,prefixes){
  const read=lettersOf(letters);if(!read||!prefixes?.size||prefixes.has(read))return read;
  let best=null,bestD=Infinity,tie=false;
  for(const p of prefixes){const d=lettersDistance(read,p);if(d<bestD){best=p;bestD=d;tie=false;}else if(d===bestD)tie=true;}
  return bestD<=1&&!tie&&read.length>=2?best:read;
}

// Changes each form row's member ID and ring to the registered member and
// bonded ring that fit its boxes best (when one clearly does). Keeps what was
// read when nothing fits well. birds: null when the club has no bonding.
// pastRings: Map member id → rings entered in earlier races; used when the club
// has no bonding (a member mostly races the same birds). A new bird is normal
// there, so no fit is not flagged as unsure.
export function matchFormRows(rows,members,birds,pastRings=null){
  const prefixes=knownPrefixes([...(birds||[]).map(bird=>bird.ring_number),...[...(pastRings?.values()||[])].flat()]);
  for(const row of rows){
    const memberRead=row.member_no_digits||[];
    if(memberRead.length){
      const candidates=(members||[]).filter(member=>digitsOf(member.member_no)).map(member=>({item:member,score:digitsScore(memberRead,digitsOf(member.member_no),memberLeading)}));
      const best=pickBest(candidates,memberRead.length);
      row.memberRead=row.member_no;
      if(best){row.member_no=String(best.item.member_no);row.memberMatched=row.member_no!==row.memberRead;}
      row.memberSure=Boolean(best);
    }
    // Ring letters: snapped to a prefix the club uses when one letter is off.
    if(row.ring_prefix){const snapped=snapPrefix(row.ring_prefix,prefixes);if(snapped!==lettersOf(row.ring_prefix)){row.prefixRead=row.ring_prefix;row.ring_prefix=snapped;row.pigeon_ring=[row.ring_prefix,row.ring_number].filter(Boolean).join(' ');}}
    const ringRead=row.ring_number_digits||[];
    if(!ringRead.length)continue;
    const code=String(row.member_no).trim().toUpperCase();
    const member=(members||[]).find(item=>String(item.member_no).trim().toUpperCase()===code);
    if(!member)continue;
    const letters=lettersOf(row.ring_prefix),usesLetters=(row.prefixBoxes||[]).length>0;
    const score=ring=>digitsScore(ringRead,digitsOf(ring),ringLeading)+(usesLetters&&letters?lettersDistance(letters,lettersOf(ring))*Math.log(.15):0);
    let pool=null,kind='bonded';
    if(birds)pool=birds.filter(bird=>bird.member_id===member.id&&bird.status==='active'&&digitsOf(bird.ring_number)).map(bird=>({item:bird.ring_number,score:score(bird.ring_number)}));
    else if(pastRings?.get(member.id)?.length){kind='earlier';pool=[...new Set(pastRings.get(member.id))].filter(digitsOf).map(ring=>({item:ring,score:score(ring)}));}
    if(!pool)continue;
    const best=pickBest(pool,ringRead.length);
    row.ringRead=row.pigeon_ring;row.ringMatchKind=kind;
    if(best){row.pigeon_ring=String(best.item);row.ringMatched=row.pigeon_ring.toUpperCase()!==String(row.ringRead||'').toUpperCase();}
    row.ringSure=kind==='bonded'?Boolean(best):(best?true:undefined);
  }
  return rows;
}

// Stickers are usually stuck on a sheet in number order. A sticker whose barcode
// was not read (only its printed number, or nothing) gets the number its
// neighbours say it should have, when two read barcodes agree on the sequence.
// Returns [{row, number}] to check against the registry; the caller applies them.
export function stickerSequenceGuesses(rows){
  const sure=rows.map(row=>row.barcodeDetected&&/^\d{1,18}$/.test(String(row.barcode||'').trim())?String(row.barcode).trim():null);
  const out=[];
  rows.forEach((row,i)=>{
    if(sure[i]||row.saved||row.noSticker)return;
    const before=[],after=[];
    for(let k=i-1;k>=0&&before.length<2;k--)if(sure[k])before.push(k);
    for(let k=i+1;k<rows.length&&after.length<2;k++)if(sure[k])after.push(k);
    const pairs=[];
    if(before[0]!==undefined&&after[0]!==undefined)pairs.push([before[0],after[0]]);
    if(before.length===2)pairs.push([before[1],before[0]]);
    if(after.length===2)pairs.push([after[0],after[1]]);
    for(const [a,b] of pairs){
      const na=BigInt(sure[a]),nb=BigInt(sure[b]),width=sure[a].length;
      if(sure[b].length!==width||nb-na!==BigInt(b-a))continue;          // not one apart per row
      const guess=String(na+BigInt(i-a));if(guess.length>width||BigInt(guess)<0n)continue;
      const number=guess.padStart(width,'0'),read=digitsOf(row.barcode);
      // What was read of the printed number must not disagree much (2 digits at most).
      if(read&&(read.length!==number.length||[...read].filter((d,k)=>d!==number[k]).length>2))continue;
      out.push({row,number});break;
    }
  });
  return out;
}
