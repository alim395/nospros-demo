class_name DownloadEntry
extends Resource

@export var fileName : String = "Untitled"
@export var fileType : String = "txt"
@export var fileTypeLong : String = "Text Document"
@export var filesize_num : float = 1.0
@export var filesize_unit : globalParameters.filesize_unit = globalParameters.filesize_unit.KB
@export var websiteSource : String = "example.com"
## Seconds the fake download takes. 0 = estimate from size
@export var duration : float = 0.0
## What actually gets delivered
@export var payload : Resource
## Folder shown in the progress dialog
@export var saveLocation : String = "C:\\My Documents"


func _init(
		p_fileName : String = "Untitled",
		p_fileType : String = "txt",
		p_fileTypeLong : String = "Text Document",
		p_filesize_num : float = 1.0,
		p_filesize_unit : globalParameters.filesize_unit = globalParameters.filesize_unit.KB,
		p_websiteSource : String = "example.com",
		p_duration : float = 0.0,
		p_payload : Resource = null) -> void:
	fileName = p_fileName
	fileType = p_fileType
	fileTypeLong = p_fileTypeLong
	filesize_num = maxf(p_filesize_num, 1.0)
	filesize_unit = p_filesize_unit
	websiteSource = p_websiteSource
	duration = p_duration
	payload = p_payload
