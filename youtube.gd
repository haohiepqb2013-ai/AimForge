extends RefCounted
# A link identifies a recording in the local library. No server or browser.
const HOSTS=["youtube.com","www.youtube.com","m.youtube.com","music.youtube.com","youtu.be","www.youtu.be","www.youtube-nocookie.com"]
static func valid(id):
	if id.length()!=11:return false
	for ch in id:
		if not "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-".contains(ch):return false
	return true

static func parse(link):
	var parts=link.split("/")
	if parts.size()<3 or not parts[2].to_lower() in HOSTS:return ""
	if parts.size()<4:return "invalid"
	var id=""
	var path=parts[3].split("#")[0].split("?")[0]
	if parts[2].to_lower().ends_with("youtu.be"):id=path
	elif path=="watch":
		for param in link.split("#")[0].get_slice("?",1).split("&"):
			if param.begins_with("v="):id=param.substr(2)
	elif path in ["shorts","live","embed"] and parts.size()>4:
		id=parts[4].split("#")[0].split("?")[0]
	return id if valid(id) else "invalid"

static func lookup(id,tracks):
	if not valid(id):return -1
	for i in tracks.size():
		var row=tracks[i]
		if row.has("file") and (row.get("video_id","")==id or row.title==id or row.title.ends_with("["+id+"]")):return i+1
	return -1
