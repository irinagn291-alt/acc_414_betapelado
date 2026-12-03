import re,json,hashlib,plistlib
from pathlib import Path
p=Path(__file__).resolve().parents[1]
issues=[];book=json.loads((p/'Resources/Localizable.xcstrings').read_text())['strings'];langs={'en-AU', 'nl', 'fr', 'en-GB', 'de', 'it', 'da', 'es', 'nb', 'sv', 'ko', 'fr-CA', 'pt-BR', 'fi', 'en', 'en-CA', 'ja', 'en-US'}
for k,v in book.items():
 if set(v['localizations'])!=langs:issues.append('Missing locale: '+k)
for f in (p/'Sources').glob('*.swift'):
 s=f.read_text()
 for key in set(re.findall(r'(?:kL|kFormat)\("([a-z_]+)"',s)+re.findall(r'(?:key|title|detail):"([a-z_]+)"',s)):
  if key not in book:issues.append(f'{f.name}: missing key {key}')
for folder in ['Sources','Resources','Config','PeladaPitch.xcodeproj','Metadata']:
 for f in (p/folder).rglob('*'):
  if f.is_file() and f.suffix in {'.swift','.json','.xcstrings','.plist','.pbxproj','.xcscheme','.entitlements','.txt','.md'}:
   s=f.read_text(errors='replace')
   if re.search(re.escape(str(Path.home().parent)+'/')+'|'+re.escape(Path.home().name)+r'|MacBook|\.local\b',s):issues.append('Machine trace: '+str(f.relative_to(p)))
   if folder in ['Resources','Metadata'] and re.search(r'\b(?:bet|casino|jackpot|odds|aposta|apostar)\b',s,re.I):issues.append('Unwanted vocabulary: '+f.name)
text=(p/'PeladaPitch.xcodeproj/project.pbxproj').read_text();ids=set(re.findall(r'"([A-F0-9]{24})" = \{',text));collisions=[]
factory=p.parents[3]
for f in (factory/'output').rglob('project.pbxproj'):
 if f.resolve()==(p/'PeladaPitch.xcodeproj/project.pbxproj').resolve():continue
 common=ids & set(re.findall(r'\b[A-F0-9]{24}\b',f.read_text(errors='ignore')))
 if common:collisions.append({'project':str(f.relative_to(factory)),'ids':sorted(common)})
if collisions:issues.append('UUID collision')
result={'swift_files':len(list((p/'Sources').glob('*.swift')))+len(list((p/'Tests').glob('*.swift'))),'localization_keys':len(book),'locales':sorted(langs),'project_objects':len(ids),'uuid_collisions':collisions,'issues':issues}
(p/'QA/static-audit.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));raise SystemExit(bool(issues))
