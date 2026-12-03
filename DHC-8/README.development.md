##	Development Guidelines


###	Naming Conventions

*	Folder Names are written capitalised ("_F_older"), File Names are written all-lowercase
	*	Exception: Reserved Folder Names ("gui", "src")
*	The official model designators are used wherever possible (as they appear in the Type Certificates, see README.references.md):
	*	DHC-8
	*	DHC-8-100 (or, where appropriate, DHC-8-102 / -103 / -106)
	*	DHC-8-200 (or, where appropriate, DHC-8-201 / -202)
	*	DHC-8-300 (or, where appropriate, DHC-8-301 / -311 / -314 / -315)
	*	DHC-8-400 (or, where appropriate, DHC-8-401 / -402)
	*	Marketing Names (e.g. "QSeries", "Q400" etc. are avoided)
*	Files relating to only (major) variant are titled "...-100"/"...-200"/"...-300"/"...-400"
*	Files relating to more (major) variants are titled e.g. "...-123", "...-12" (adding the first digit of the related model number)
*	Exception: Model Root XMLs (the files called by `<sim><model><path>`) are titled in accordance with ICAO designators:
	*	DH8A
	*	DH8B
	*	DH8C
	*	DH8D
*	Dashes ("-") are replaced by underscores ("_") for nasal modules
