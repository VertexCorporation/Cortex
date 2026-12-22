# Cost model for Cortex cloud sync. Prices: USD, list price, Dec 2026.
FS_READ=0.03/1e5; FS_WRITE=0.09/1e5; FS_DEL=0.01/1e5; FS_GIB_MONTH=0.000205479*730  # ~0.15
GCS_GB=0.026; GCS_EGRESS=0.12; GCS_UP_OP=0.05/1e4; GCS_DL_OP=0.004/1e4
R2_GB=0.015; R2_A=4.50/1e6; R2_B=0.36/1e6
GiB=2**30

def model(users, months=12):
    # per syncing user per month
    msgs=300            # 150 user + 150 assistant messages
    msg_writes=msgs*1.15 # debounce + content-hash dedupe leaves ~15% re-writes (edits/regenerations)
    conv_writes=60      # ~30 new chats, coalesced metadata updates
    tomb=20             # deletes become tombstone writes
    meta_writes=12      # usage counter / state doc, piggybacked per push batch (approx)
    writes=msg_writes+conv_writes+tomb+meta_writes
    devices=1.6
    other=devices-1
    change_reads=(msg_writes+conv_writes+tomb)*other
    idle_reads=devices*6*30*3   # 6 syncs/day/device * 3 reads (state doc + 2 empty delta queries)
    new_device_reads=0.05*2500  # 5% of users bootstrap a new device/month with ~2,500 docs
    reads=change_reads+idle_reads+new_device_reads
    doc_bytes=2.0*1024          # avg stored bytes incl. metadata+index overhead
    new_bytes=(msgs+30)*doc_bytes
    # media (only users with media sync on: 50%)
    media_share=0.5; media_items=20; media_mb=0.8
    media_up_gb=media_share*media_items*media_mb/1024
    media_down_gb=media_up_gb*other
    rows=[]
    stored_docs_gib=0; stored_media_gb=0
    tot={}
    for m in range(1,months+1):
        stored_docs_gib+=users*new_bytes/GiB
        stored_media_gb+=users*media_up_gb
        fs=users*(reads*FS_READ+writes*FS_WRITE)+stored_docs_gib*FS_GIB_MONTH
        gcs=stored_media_gb*GCS_GB+users*media_down_gb*GCS_EGRESS+users*media_share*media_items*(GCS_UP_OP+other*GCS_DL_OP)
        r2=stored_media_gb*R2_GB+users*media_share*media_items*(R2_A+other*R2_B)
        rows.append((m,fs,gcs,r2,stored_docs_gib,stored_media_gb))
    per_user=dict(writes=writes,reads=reads,new_kib=new_bytes/1024,media_up_mb=media_up_gb*1024,media_down_mb=media_down_gb*1024)
    return per_user,rows

for users in (100_000,500_000):
    pu,rows=model(users)
    print(f"\n== {users:,} syncing users ==")
    print({k:round(v,1) for k,v in pu.items()})
    for m,fs,gcs,r2,d,md in rows:
        if m in (1,6,12):
            print(f"month {m:2}: firestore ${fs:,.0f}  media(GCS) ${gcs:,.0f}  media(R2) ${r2:,.0f}  docs {d:,.0f} GiB  media {md:,.0f} GB")
# naive comparison: listeners + full redownload on every launch
users=100_000; launches=4*30; history_docs=1500
naive=users*1.6*launches*history_docs*FS_READ
print(f"\nNaive full re-download at each launch (100k users, 1.5k docs): ${naive:,.0f}/month in reads alone")
listener=users*1.6*(300*1.15+60)*0.6*FS_READ
print(f"Listener (snapshot) approach extra cost is small per change but keeps sockets open; reads ~= ${listener:,.0f}/month plus 1 read per doc on every reconnect")
