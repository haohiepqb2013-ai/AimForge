"""Import licensed local assets only. Usage: python import_visuals.py ZIP_DIRECTORY"""
from pathlib import Path
import sys,json,hashlib,zipfile,shutil,tempfile
root=Path(__file__).resolve().parent
source=Path(sys.argv[1])
files=json.loads((root/'visual_assets.sha256.json').read_text())
with tempfile.TemporaryDirectory() as tmp:
 for rel,digest in files.items():
  staged=rel.endswith('.glb') and not rel.endswith('native.glb')
  pack='Staged-Models' if staged else ('NativeRig' if rel.endswith('.glb') else 'Visual-Runtime-Fix')
  with zipfile.ZipFile(source/('AimForge-'+pack+'.zip')) as z:
   data=z.read('staging/'+rel[4:] if staged else 'payload/'+rel)
  if hashlib.sha256(data).hexdigest()!=digest:raise ValueError(rel)
  (Path(tmp)/Path(rel).name).write_bytes(data)
 backup=Path(tempfile.mkdtemp(prefix='AimForge-backup-',dir=root.parent))
 print('Backup',backup)
 for rel in files:
  target=root/rel
  if target.exists():
   (backup/rel).parent.mkdir(parents=True,exist_ok=True)
   shutil.copy2(target,backup/rel)
  target.parent.mkdir(parents=True,exist_ok=True)
  shutil.copyfile(Path(tmp)/target.name,target)
 print('Verified and installed',len(files))
