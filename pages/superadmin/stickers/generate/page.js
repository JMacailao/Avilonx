import { supabase, message, authError, printHtml } from '../../../../assets/js/shared.js';
import { loadBarcodeRenderer, barcodePngDataUrl, stickerGroups, stickerSheetTable, wordStickerDocument, stickerPreviewCell, drawStickerPreviews, stickerPreviewStyle, stickerBarcodeValue, STICKER_BARCODE, DEFAULT_STICKER_LABEL, stickerLogoDataUrl, stickerLayout, stickerMinimumWidths, DEFAULT_STICKER_SIZE, STICKER_SIZE_PRESETS, DEFAULT_STICKER_BORDER_MM, STICKER_BORDER_RANGE_MM, BARCODE_QUIET_MM, BARCODE_QUIET_RANGE_MM, STICKER_FONT_SIZES_PT, STICKER_PAD_RANGE_MM } from '../shared.js';

// Sizes are shown and entered in centimetres (6.3, 0.5) or millimetres (63, 5), as chosen;
// they are kept in millimetres. The border line follows the same unit.
let unit='cm';
const show=mm=>String(unit==='mm'?Math.round(mm*100)/100:Math.round(mm/10*1000)/1000);
const cm=show;
const UNIT_INPUTS={cm:{size:{min:.5,max:28,step:.05},border:{min:0,max:STICKER_BORDER_RANGE_MM[1]/10,step:.005},quiet:{min:BARCODE_QUIET_RANGE_MM[0]/10,max:BARCODE_QUIET_RANGE_MM[1]/10,step:.01},pad:{min:0,max:STICKER_PAD_RANGE_MM[1]/10,step:.01}},mm:{size:{min:5,max:280,step:.5},border:{min:0,max:STICKER_BORDER_RANGE_MM[1],step:.05},quiet:{min:BARCODE_QUIET_RANGE_MM[0],max:BARCODE_QUIET_RANGE_MM[1],step:.1},pad:{min:0,max:STICKER_PAD_RANGE_MM[1],step:.1}}};
const SIZE_KEY='avilonx.stickerSize';
const savedSize=()=>{try{return JSON.parse(localStorage.getItem(SIZE_KEY)||'null');}catch{return null;}};
// Splits a whole width between the left and right columns in the default
// proportions (2.85 : 3.45), moving width across when a column would fall below
// the smallest size that still scans.
function splitWholeWidth(totalMm,heightMm,quietMm,fontPt){
  const min=stickerMinimumWidths(heightMm,quietMm,fontPt),round=v=>Math.round(v*100)/100;
  const ratio=DEFAULT_STICKER_SIZE.refWidthMm/(DEFAULT_STICKER_SIZE.refWidthMm+DEFAULT_STICKER_SIZE.labelWidthMm);
  let left=Math.max(min.refWidthMm,totalMm*ratio),right=totalMm-left;
  if(right<min.labelWidthMm){right=min.labelWidthMm;left=totalMm-right;}
  if(!(left>=min.refWidthMm))return {heightMm,refWidthMm:totalMm*ratio,labelWidthMm:totalMm*(1-ratio),tooNarrowMm:round(min.refWidthMm+min.labelWidthMm)};
  return {heightMm,refWidthMm:round(left),labelWidthMm:round(right)};
}
export async function render(view){
  view.innerHTML=`<div class="split-heading"><div><h2>Generate Sticker</h2></div></div><div class="sticker-generator"><section class="panel sticker-settings"><h3>Batch settings</h3><form id="sticker-batch-form" class="sticker-settings-form"><div class="sticker-settings-row"><label class="field"><span>Sticker batch quantity</span><input name="quantity" type="number" min="1" max="500" step="1" inputmode="numeric" value="20" required></label><label class="field"><span>Label text</span><input name="sticker_label" maxlength="8" value="${DEFAULT_STICKER_LABEL}" autocomplete="off" autocapitalize="characters" spellcheck="false" title="Printed next to the logo. Up to 8 characters; leave blank for the logo only."></label></div><div class="sticker-settings-row sticker-settings-row-wide"><label class="field"><span>Sticker size (preset)</span><select name="size_preset"><option value="">Custom</option>${STICKER_SIZE_PRESETS.map(p=>`<option value="${p.key}">${p.key} · ${p.name}</option>`).join('')}</select></label><label class="field"><span>Paper (A4)</span><select name="size_orientation"><option value="portrait">Portrait</option><option value="landscape">Landscape</option></select></label></div><div class="sticker-settings-row"><label class="field"><span>Unit</span><select name="size_unit"><option value="cm">Centimetres (cm)</option><option value="mm">Millimetres (mm)</option></select></label><label class="field"><span>Border line thickness</span><span class="input-unit"><input name="border_width" type="number" min="0" step="0.005" inputmode="decimal" title="The line around each sticker. 0 = no line."><span data-unit-label>cm</span></span></label><label class="field"><span>Font size</span><select name="font_size" title="The size of the sticker numbers. Auto grows with the sticker height."><option value="">Auto</option>${STICKER_FONT_SIZES_PT.map(pt=>`<option value="${pt}">${pt} pt</option>`).join('')}</select></label><label class="field"><span>Space between barcode and border</span><span class="input-unit"><input name="barcode_space" type="number" step="0.01" inputmode="decimal" placeholder="Auto" title="White space on each side of a barcode, before the box line. Scanners need it. Leave blank for Auto."><span data-unit-label>cm</span></span></label></div><div class="sticker-settings-row sticker-pad-row"><label class="field"><span>Space top</span><span class="input-unit"><input name="pad_top" type="number" step="0.01" min="0" inputmode="decimal" placeholder="Auto" title="Space between the border line and the top of the barcode. Leave blank for Auto (none)."><span data-unit-label>cm</span></span></label><label class="field"><span>Space bottom</span><span class="input-unit"><input name="pad_bottom" type="number" step="0.01" min="0" inputmode="decimal" placeholder="Auto" title="Space between the numbers and the bottom border line. Leave blank for Auto (none)."><span data-unit-label>cm</span></span></label><label class="sticker-pad-same"><input type="checkbox" name="pad_same" checked> Same top and bottom</label></div><div class="sticker-size-modes" role="radiogroup" aria-label="How to set the size"><label><input type="radio" name="size_mode" value="whole" checked> Whole stub: height and width</label><label><input type="radio" name="size_mode" value="columns"> Custom columns</label></div><div class="sticker-size-grid"><label class="field"><span>Height</span><span class="input-unit"><input name="size_height" type="number" min="0.5" max="28" step="0.05" inputmode="decimal" data-size-input><span data-unit-label>cm</span></span></label><label class="field" data-size-whole><span>Whole width</span><span class="input-unit"><input name="size_width" type="number" min="0.5" max="28" step="0.05" inputmode="decimal" data-size-input><span data-unit-label>cm</span></span></label><label class="field" data-size-columns hidden><span>Left stub</span><span class="input-unit"><input name="size_left" type="number" min="0.5" max="28" step="0.05" inputmode="decimal" data-size-input><span data-unit-label>cm</span></span></label><label class="field" data-size-columns hidden><span>Right label</span><span class="input-unit"><input name="size_right" type="number" min="0.5" max="28" step="0.05" inputmode="decimal" data-size-input><span data-unit-label>cm</span></span></label></div><p class="small sticker-size-summary" data-size-summary aria-live="polite"></p><button class="text-button" type="button" data-size-reset>Reset to 6.3 × 0.5 cm</button><p class="small" data-border-note></p><hr class="sticker-settings-rule"><label class="sticker-registration-toggle"><input name="register_stickers" type="checkbox" checked><span><strong>Register stickers now</strong><small>Registered stickers can be used by any club.</small></span></label><button class="button primary sticker-generate-button" type="submit">Generate and register stickers</button><details class="sticker-help"><summary>How the stickers work</summary><p class="small">Each sticker gets the next 8-digit reference number for this year (6-digit serial + 2-digit year, e.g. 00012326) and a random 6-digit secret code. The <strong>reference stub</strong> (left) has a barcode of the number, scanned or typed to register the race entry. The <strong>clocking label</strong> (right) has the barcode of the secret code, which the member scans to clock; keep it hidden until clocking. Stickers generated without registering are saved but inactive until registered on Register Sticker. Barcodes and text scale to the chosen size.</p></details></form></section><section class="panel sticker-batch" data-sticker-preview-panel><div class="sticker-batch-head"><div><h3>Generated sticker batch</h3><p class="small" data-sticker-batch-note>No batch yet.</p></div><div class="sticker-actions"><span class="sticker-zoom" role="group" aria-label="Preview zoom"><button class="button secondary" type="button" data-zoom="-" aria-label="Zoom out">−</button><button class="button secondary" type="button" data-zoom="fit">Fit</button><button class="button secondary" type="button" data-zoom="+" aria-label="Zoom in">+</button></span><button class="button secondary" type="button" data-export-word disabled>Export Word</button><button class="button primary" type="button" data-print-stickers disabled>Print</button></div></div><div class="sticker-preview-frame" data-sticker-preview><p class="sticker-preview-empty">Generate a batch to see the stickers here.</p></div><div class="sticker-batch-foot"><span class="sticker-foot-item"><span aria-hidden="true">▥</span> <strong data-foot-size>—</strong> per sticker</span><span class="sticker-foot-item"><span aria-hidden="true">▯</span> <strong data-foot-perpage>—</strong> per A4 sheet</span><span class="sticker-foot-note">Print at 100% scale</span></div></section></div>`;
  const form=view.querySelector('#sticker-batch-form'),preview=view.querySelector('[data-sticker-preview]'),registerToggle=form.elements.register_stickers,generateButton=form.querySelector('[type=submit]');let generatedCodes=[],generatedRegistered=true;
  // The size fields keep their arrow steps, but any typed value is fine (0.018 cm, 28.47 mm):
  // the browser's step check must not block Generate. The quantity is checked on submit.
  form.noValidate=true;
  registerToggle.onchange=()=>{generateButton.textContent=registerToggle.checked?'Generate and register stickers':'Generate without registering';};
  // Sticker size: whole width (split automatically) or custom left/right columns.
  const sizeFields=form.elements,summary=view.querySelector('[data-size-summary]');let layout=null;
  const toMm=value=>Math.round(Number(value)*(unit==='mm'?1:10)*1000)/1000;
  const borderNote=view.querySelector('[data-border-note]'),resetButton=view.querySelector('[data-size-reset]');
  // The unit: labels, input limits and the reset button follow it.
  const showUnit=()=>{
    view.querySelectorAll('[data-unit-label]').forEach(el=>{el.textContent=unit;});
    view.querySelectorAll('[data-size-input]').forEach(input=>Object.assign(input,UNIT_INPUTS[unit].size));
    Object.assign(sizeFields.border_width,UNIT_INPUTS[unit].border);
    Object.assign(sizeFields.barcode_space,UNIT_INPUTS[unit].quiet);
    Object.assign(sizeFields.pad_top,UNIT_INPUTS[unit].pad);Object.assign(sizeFields.pad_bottom,UNIT_INPUTS[unit].pad);
    resetButton.textContent=`Reset to ${show(DEFAULT_STICKER_SIZE.refWidthMm+DEFAULT_STICKER_SIZE.labelWidthMm)} × ${show(DEFAULT_STICKER_SIZE.heightMm)} ${unit}`;
  };
  // Space top and bottom: blank = Auto (none). "Same top and bottom" copies top to bottom.
  const readPad=name=>sizeFields[name].value===''?null:toMm(sizeFields[name].value);
  const syncPad=()=>{const same=sizeFields.pad_same.checked;sizeFields.pad_bottom.disabled=same;if(same)sizeFields.pad_bottom.value=sizeFields.pad_top.value;};
  const readQuiet=()=>sizeFields.barcode_space.value===''?null:toMm(sizeFields.barcode_space.value);
  const readBorder=()=>sizeFields.border_width.value===''?DEFAULT_STICKER_BORDER_MM:toMm(sizeFields.border_width.value);
  const applySize=size=>{sizeFields.size_height.value=cm(size.heightMm);sizeFields.size_width.value=cm(size.refWidthMm+size.labelWidthMm);sizeFields.size_left.value=cm(size.refWidthMm);sizeFields.size_right.value=cm(size.labelWidthMm);};
  const readSize=()=>{
    const heightMm=toMm(sizeFields.size_height.value);
    const orientation=sizeFields.size_orientation.value;
    const extra={orientation,borderMm:readBorder(),quietMm:readQuiet(),padTopMm:readPad('pad_top'),padBottomMm:sizeFields.pad_same.checked?readPad('pad_top'):readPad('pad_bottom'),fontPt:sizeFields.font_size.value?Number(sizeFields.font_size.value):null,unit};
    if(sizeFields.size_mode.value==='columns')return {heightMm,refWidthMm:toMm(sizeFields.size_left.value),labelWidthMm:toMm(sizeFields.size_right.value),...extra};
    // A space out of range is reported by stickerLayout, not as a too-narrow width.
    const q=extra.quietMm!=null&&extra.quietMm>=BARCODE_QUIET_RANGE_MM[0]&&extra.quietMm<=BARCODE_QUIET_RANGE_MM[1]?extra.quietMm:null;
    const split=splitWholeWidth(toMm(sizeFields.size_width.value),heightMm,q,extra.fontPt);
    if(q!==extra.quietMm)delete split.tooNarrowMm;
    return {...split,...extra};
  };
  // Footer under the preview: size per sticker and how many fit per sheet.
  const footSize=view.querySelector('[data-foot-size]'),footPerPage=view.querySelector('[data-foot-perpage]'),exportButton=view.querySelector('[data-export-word]'),printButton=view.querySelector('[data-print-stickers]');
  const updateToggleLabel=()=>{
    const ok=layout&&!layout.errors;
    footSize.textContent=ok?`${cm(layout.setWidthMm)} × ${cm(layout.heightMm)} ${unit}`:'—';
    footPerPage.textContent=ok?`${layout.perPage}`:'—';
    footPerPage.parentElement.title=ok?`${layout.perRow} across × ${layout.rows} down, A4 ${layout.orientation}`:'';
    exportButton.disabled=printButton.disabled=!ok||!generatedCodes.length;
  };
  // Preset choices fill in height and both column widths; editing any number
  // afterwards shows "Custom" unless it still matches a preset.
  const matchingPreset=l=>l&&!l.errors?STICKER_SIZE_PRESETS.find(p=>Math.abs(p.heightMm-l.heightMm)<.01&&Math.abs(p.refWidthMm-l.refWidthMm)<.01&&Math.abs(p.labelWidthMm-l.labelWidthMm)<.01):null;
  const refreshPresetLabels=()=>{const orientation=sizeFields.size_orientation.value;[...sizeFields.size_preset.options].forEach(option=>{const p=STICKER_SIZE_PRESETS.find(x=>x.key===option.value);if(p){option.textContent=`${p.key} · ${p.name}`;option.title=`${cm(p.heightMm)} × ${cm(p.refWidthMm+p.labelWidthMm)} ${unit}, ${stickerLayout({...p,orientation}).perPage} per A4 ${orientation}`;}});};
  sizeFields.size_orientation.addEventListener('change',()=>{refreshPresetLabels();updateSize();});
  sizeFields.size_preset.addEventListener('change',()=>{
    const preset=STICKER_SIZE_PRESETS.find(p=>p.key===sizeFields.size_preset.value);if(!preset)return;
    applySize(preset);form.querySelector('input[name=size_mode][value=columns]').checked=true;updateSize();
  });
  const updateSize=({rerender=true}={})=>{
    const columns=sizeFields.size_mode.value==='columns';
    view.querySelectorAll('[data-size-columns]').forEach(el=>el.hidden=!columns);view.querySelector('[data-size-whole]').hidden=columns;
    const size=readSize();
    // A font too big for the height is said first (it is why the width is too narrow).
    const fontError=size.tooNarrowMm&&size.fontPt!=null?stickerLayout({...size,refWidthMm:100,labelWidthMm:100}).errors?.find(e=>/^(Font size|Space top)/.test(e)):null;
    layout=fontError?{errors:[fontError]}:size.tooNarrowMm?{errors:[`The whole stub must be at least ${cm(size.tooNarrowMm)} ${unit} wide at this height, or the barcodes are too small to scan.`]}:stickerLayout(size);
    if(layout.errors){summary.textContent=layout.errors.join(' ');summary.className='small notice error sticker-size-summary';sizeFields.size_preset.value='';updateToggleLabel();if(rerender)showBatch().catch(error=>message(error.message,'error'));return;}
    summary.className='small sticker-size-summary';
    const u=` ${unit}`;
    summary.textContent=`${cm(layout.setWidthMm)} × ${cm(layout.heightMm)}${u}: left ${cm(layout.refWidthMm)}${u} + right ${cm(layout.labelWidthMm)}${u}. Fits ${layout.perPage} per A4 ${layout.orientation} (${layout.perRow} across × ${layout.rows} down). Barcodes ${cm(layout.refBarcode.widthMm)} and ${cm(layout.clockBarcode.widthMm)} × ${cm(layout.clockBarcode.heightMm)}${u}; text ${layout.textPt} pt${sizeFields.font_size.value?'':' (Auto)'}.`;
    borderNote.textContent=layout.borderMm>0?`Border line ${cm(layout.borderMm)}${u} (about ${Math.round(layout.borderMm/.3528*100)/100} pt), solid.${layout.borderMm>.5?' A thick line close to a barcode can stop it scanning: test-print one sheet.':''}`:'No border line.';
    borderNote.textContent+=` Space between barcode and border: ${layout.quietMm==null?`Auto (${cm(layout.gapMm)}${u})`:`${cm(layout.quietMm)}${u}`}.${layout.quietMm!=null&&layout.quietMm<BARCODE_QUIET_MM?` Less than ${cm(BARCODE_QUIET_MM)}${u} can stop a barcode scanning: test-print one sheet.`:''}`;
    const pads=[layout.padTopMm,layout.padBottomMm];
    borderNote.textContent+=` Space top and bottom: ${pads.every(v=>v==null)?'Auto (none)':pads[0]===pads[1]?`${cm(pads[0])}${u} each`:`top ${cm(pads[0]??0)}${u}, bottom ${cm(pads[1]??0)}${u}`}.`;
    if(!columns){sizeFields.size_left.value=cm(layout.refWidthMm);sizeFields.size_right.value=cm(layout.labelWidthMm);}
    else sizeFields.size_width.value=cm(layout.setWidthMm);
    try{localStorage.setItem(SIZE_KEY,JSON.stringify({mode:sizeFields.size_mode.value,orientation:layout.orientation,heightMm:layout.heightMm,refWidthMm:layout.refWidthMm,labelWidthMm:layout.labelWidthMm,borderMm:layout.borderMm,quietMm:layout.quietMm,padTopMm:layout.padTopMm,padBottomMm:layout.padBottomMm,padSame:sizeFields.pad_same.checked,fontPt:sizeFields.font_size.value?Number(sizeFields.font_size.value):null,unit}));}catch{}
    sizeFields.size_preset.value=matchingPreset(layout)?.key||'';
    updateToggleLabel();
    if(rerender)showBatch().catch(error=>message(error.message,'error'));
  };
  const saved=savedSize();
  if(saved?.unit==='mm')unit='mm';
  sizeFields.size_unit.value=unit;showUnit();
  sizeFields.border_width.value=show(Number.isFinite(saved?.borderMm)?saved.borderMm:DEFAULT_STICKER_BORDER_MM);
  sizeFields.barcode_space.value=Number.isFinite(saved?.quietMm)?show(saved.quietMm):'';
  if(STICKER_FONT_SIZES_PT.includes(saved?.fontPt))sizeFields.font_size.value=String(saved.fontPt);
  if(saved?.padSame===false)sizeFields.pad_same.checked=false;
  sizeFields.pad_top.value=Number.isFinite(saved?.padTopMm)?show(saved.padTopMm):'';
  sizeFields.pad_bottom.value=Number.isFinite(saved?.padBottomMm)?show(saved.padBottomMm):'';
  syncPad();
  applySize(saved&&saved.heightMm?saved:DEFAULT_STICKER_SIZE);
  // Changing the unit converts the numbers shown (the size itself stays the same).
  sizeFields.size_unit.addEventListener('change',()=>{
    const size=readSize(),border=readBorder(),quiet=readQuiet(),padTop=readPad('pad_top'),padBottom=readPad('pad_bottom');
    unit=sizeFields.size_unit.value==='mm'?'mm':'cm';showUnit();
    applySize(size.refWidthMm?size:DEFAULT_STICKER_SIZE);sizeFields.border_width.value=show(border);sizeFields.barcode_space.value=quiet==null?'':show(quiet);sizeFields.pad_top.value=padTop==null?'':show(padTop);sizeFields.pad_bottom.value=padBottom==null?'':show(padBottom);
    refreshPresetLabels();updateSize();
  });
  sizeFields.border_width.addEventListener('input',()=>updateSize());
  sizeFields.barcode_space.addEventListener('input',()=>updateSize());
  sizeFields.font_size.addEventListener('change',()=>updateSize());
  sizeFields.pad_top.addEventListener('input',()=>{syncPad();updateSize();});
  sizeFields.pad_bottom.addEventListener('input',()=>updateSize());
  sizeFields.pad_same.addEventListener('change',()=>{syncPad();updateSize();});
  if(saved?.orientation==='landscape')sizeFields.size_orientation.value='landscape';
  if(saved?.mode==='columns')form.querySelector('input[name=size_mode][value=columns]').checked=true;
  ['size_height','size_width','size_left','size_right'].forEach(name=>sizeFields[name].addEventListener('input',()=>updateSize()));
  form.querySelectorAll('input[name=size_mode]').forEach(radio=>radio.addEventListener('change',()=>updateSize()));
  resetButton.onclick=()=>{applySize(DEFAULT_STICKER_SIZE);sizeFields.border_width.value=show(DEFAULT_STICKER_BORDER_MM);sizeFields.barcode_space.value='';sizeFields.font_size.value='';sizeFields.pad_top.value='';sizeFields.pad_bottom.value='';sizeFields.pad_same.checked=true;syncPad();form.querySelector('input[name=size_mode][value=whole]').checked=true;updateSize();};
  refreshPresetLabels();
  updateSize({rerender:false});
  const requireLayout=()=>{if(!layout||layout.errors)throw new Error(layout?.errors?.join(' ')||'Choose a sticker size first.');return layout;};
  const stickerLabelText=()=>form.elements.sticker_label.value.trim().toUpperCase().slice(0,8);
  form.elements.sticker_label.addEventListener('input',()=>{showBatch().catch(error=>message(error.message,'error'));});
  // Before a batch is generated, a sample sticker shows the settings as they are edited
  // (border, spacing, font, size, label), so they can be tried before generating.
  const SAMPLE_CODES=[{number:'00012326',scratch:'123456'}];
  let drawTicket=0;
  const showBatch=async()=>{
    const ticket=++drawTicket,sample=!generatedCodes.length,codes=sample?SAMPLE_CODES:generatedCodes;
    if(layout?.errors){preview.innerHTML=`<p class="notice error">${layout.errors.join(' ')}</p>`;return;}
    const logo=await stickerLogoDataUrl();
    if(ticket!==drawTicket)return;
    view.querySelector('[data-sticker-batch-note]').textContent=sample?'Sample sticker: it changes as you edit the settings. Generate a batch to print.':generatedRegistered?`${generatedCodes.length} registered stickers`:`${generatedCodes.length} stickers, not registered (clubs cannot use them until registered)`;updateToggleLabel();
    // A grid of stickers at their real shape, enlarged to fill the frame (the
    // printed sheet layout is unchanged).
    preview.innerHTML=stickerPreviewStyle(layout)+`<div class="sticker-gallery">${codes.map(code=>`<div class="sticker-gallery-item${sample?' is-sample':''}"><table class="sticker-sheet" style="width:${layout.setWidthMm}mm"><tbody><tr>${stickerPreviewCell(code,stickerLabelText(),logo)}</tr></tbody></table></div>`).join('')}</div>`;
    fitPreview();
    // The sample's barcodes are left blank when the barcode renderer cannot load (offline).
    try{await loadBarcodeRenderer();}catch(error){if(sample)return;throw error;}
    if(ticket!==drawTicket)return;drawStickerPreviews(preview);fitPreview();
  };
  // Preview zoom: stickers per row in the preview grid. "Fit" picks 2 (1 on
  // narrow screens); + shows fewer, bigger stickers and - more, smaller ones.
  let perRowChoice=null;
  const fitPreview=()=>{
    const gallery=preview.querySelector('.sticker-gallery');if(!gallery)return;
    const items=[...gallery.querySelectorAll('.sticker-gallery-item')];if(!items.length)return;
    const available=preview.clientWidth-16,gap=10;
    const columns=perRowChoice??(available<520||gallery.querySelector('.is-sample')?1:2);
    gallery.style.gridTemplateColumns=`repeat(${columns},minmax(0,1fr))`;
    const cellWidth=(available-gap*(columns-1))/columns;
    items.forEach(item=>{const table=item.firstElementChild;table.style.zoom='';const natural=table.scrollWidth||1;table.style.zoom=String(Math.floor(cellWidth/natural*1000)/1000);});
    view.querySelector('[data-zoom="fit"]').textContent=perRowChoice==null?'Fit':`${columns} per row`;
  };
  view.querySelectorAll('[data-zoom]').forEach(button=>button.onclick=()=>{
    const current=perRowChoice??(preview.clientWidth-16<520?1:2),step=button.dataset.zoom;
    perRowChoice=step==='fit'?null:Math.min(6,Math.max(1,current+(step==='+'?-1:1)));fitPreview();
  });
  window.addEventListener('resize',fitPreview);
  showBatch().catch(error=>message(error.message,'error'));
  form.onsubmit=async event=>{event.preventDefault();const quantity=Number(form.elements.quantity.value),shouldRegister=registerToggle.checked;if(!Number.isInteger(quantity)||quantity<1||quantity>500){message('Choose a batch quantity from 1 to 500.','error');return;}generateButton.disabled=true;registerToggle.disabled=true;generateButton.textContent=shouldRegister?'Generating and registering…':'Generating without registration…';const {data,error}=await supabase.rpc('superadmin_generate_sticker_batch',{p_quantity:quantity,p_register:shouldRegister});generateButton.disabled=false;registerToggle.disabled=false;generateButton.textContent=registerToggle.checked?'Generate and register stickers':'Generate without registering';if(error){message(authError(error),'error');return;}generatedCodes=(data||[]).map(row=>({number:String(row.barcode_number),scratch:row.scratch_code?String(row.scratch_code):''}));if(generatedCodes.some(code=>!code.scratch)){message('The scratch codes were not returned. Re-run sticker-barcodes.sql in the Supabase SQL Editor, then generate a new batch.','error');return;}generatedRegistered=Boolean(data?.[0]?.registered);if(generatedCodes.length!==quantity){message('The sticker numbers could not be loaded. Check the batch result before trying again.','error');return;}if(generatedRegistered!==shouldRegister){message('The generated batch registration result did not match the selected option. Check the sticker registry before using these codes.','error');return;}try{await showBatch();message(shouldRegister?`${generatedCodes.length} unique stickers generated and registered globally.`:`${generatedCodes.length} sticker numbers generated but not registered. They cannot be used for race entries until registered.`,shouldRegister?'success':'info');}catch(renderError){message(shouldRegister?`The stickers were registered, but the barcode preview could not load: ${renderError.message}`:`Sticker numbers were generated but not registered; the barcode preview could not load: ${renderError.message}`,'error');}};
  const buildDocument=async()=>{
    if(!generatedCodes.length)throw new Error('Generate a sticker batch first.');
    const sheetLayout=requireLayout();const pages=[];for(const group of stickerGroups(generatedCodes,sheetLayout)){const cells=await Promise.all(group.map(async code=>({...code,image:await barcodePngDataUrl(stickerBarcodeValue(code),STICKER_BARCODE),refImage:await barcodePngDataUrl(code.number,STICKER_BARCODE)})));pages.push(cells);}
    return wordStickerDocument(pages,stickerLabelText(),await stickerLogoDataUrl(),sheetLayout);
  };
  view.querySelector('[data-export-word]').onclick=async event=>{const button=event.currentTarget;button.disabled=true;button.textContent='Preparing Word…';try{const html=await buildDocument(),blob=new Blob(['\ufeff',html],{type:'application/msword;charset=utf-8'}),link=document.createElement('a'),objectUrl=URL.createObjectURL(blob);link.href=objectUrl;link.download=`avilonx-stickers-${new Date().toISOString().slice(0,10)}.doc`;link.click();URL.revokeObjectURL(objectUrl);message('Word sticker sheet downloaded. Open it in Word and print on A4 label paper.','success');}catch(error){message(error.message,'error');}finally{button.disabled=false;button.textContent='Export Word';}};
  // Printed from this page (no new tab).
  view.querySelector('[data-print-stickers]').onclick=async event=>{const button=event.currentTarget;button.disabled=true;button.textContent='Preparing…';try{await printHtml(await buildDocument());}catch(error){message(error.message,'error');}finally{button.disabled=false;button.textContent='Print';}};
}
