# 主菜单脚本 - 只用于MainScene.tscn
extends Control

func _ready() -> void:
	get_tree().paused = false
	
func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/GameScene.tscn")

func _on_help_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/HelpScene.tscn")

func _on_quit_button_pressed() -> void:
	get_tree().quit()
