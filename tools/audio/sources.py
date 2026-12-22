"""Restore reviewed audio masters outside the project pack. No account required."""
import argparse
import hashlib
import json
from pathlib import Path
from urllib.request import urlopen
from urllib.parse import urlparse


ROOT=Path(__file__).resolve().parents[2]
CACHE=ROOT/"builds"/"sources"
LIST=json.loads((ROOT/"docs"/"recordings.json").read_text(encoding="utf8"))["recordings"]


def verify(ident,meta,data):
    if len(data)!=meta["size"] or hashlib.sha256(data).hexdigest()!=meta["sha256"]:
        raise ValueError(f"{ident} does not match the reviewed recording. Check source and license.")


def master(ident,fetch=False):
    record=LIST[ident]
    link=record["media"]
    url=urlparse(link)
    if url.scheme!="https" or url.netloc!="bigsoundbank.com" or record["license"]!="CC0-1.0":
        raise ValueError("Not a reviewed source")
    name=Path(url.path).name
    if name not in (ident+".wav",ident+".flac"):
        raise ValueError("Unexpected format")
    file=CACHE/name
    if not file.exists() and fetch:
        with urlopen(link,timeout=60) as response:
            data=response.read(record["size"]+1)
        verify(ident,record,data)
        CACHE.mkdir(exist_ok=True,parents=True)
        with file.open("xb") as fp:
            fp.write(data)
    if not file.exists():
        raise FileNotFoundError("Run tools/audio/sources.py --fetch first")
    verify(ident,record,file.read_bytes())
    return file


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fetch",action="store_true",help="get any missing originals from their publisher")
    args=parser.parse_args()
    total=0
    for number,item in LIST.items():
        size=master(number,args.fetch).stat().st_size
        print(number,item["author"],item["license"],size,item["sha256"],item["url"])
        total+=size
    print(len(LIST),"verified recordings,",total,"bytes")
