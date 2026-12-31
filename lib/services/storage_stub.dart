import 'storage_base.dart';

/// Web / non-IO builds keep projects in memory for the preview session.
ProjectStorage createProjectStorage() => MemoryProjectStorage();
