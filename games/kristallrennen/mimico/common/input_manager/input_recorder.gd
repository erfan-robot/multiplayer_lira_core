@abstract
class_name InputRecorder
extends RefCounted
@abstract func record_input(_tick: int, _id: String, _input: ControllerInput) -> void
@abstract func record_keyframe(_frame: Dictionary) -> void
