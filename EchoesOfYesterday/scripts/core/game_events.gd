extends Node
## 全局信号总线(docs/02 §2.2):跨场景通信唯一通道,禁止节点跨树互引。
## 信号参数与语义如有变更,须同步 docs/02 与订阅方。

enum DissolveCause { INTERFERENCE, PARADOX }
enum MechanismCue { SWITCH_ON, DOOR_OPEN, CORE_ON, CORE_OFF, ECHO_WAIT, ECHO_RELEASE }

signal recording_started
signal recording_stopped(duration: float)
signal recording_progress(sampled_frames: int, frame_limit: int)
signal echo_spawned(echo_id: int)
signal echo_deleted(echo_id: int)
signal echo_dissolved(echo_id: int, cause: DissolveCause)
signal echo_count_changed(count: int, cap: int)
signal echo_playback_started(duration: float)
signal echo_playback_stopped
signal echo_playback_progress(echo_id: int, played_frames: int, total_frames: int)  # id 0 表示无正在回放的回声
signal echo_playback_waiting(waiting: bool)  # HUD 当前跟踪的回声是否在等待台停靠
signal time_lock_countdown(seconds: int)  # 0 表示倒计时结束
signal power_countdown(seconds: int)
signal mechanism_cue(cue: MechanismCue)
signal notify_requested(text: String)  # 面向玩家的提示(HUD 订阅,如 T-06 超限提示)
signal level_started(id: int)  # 关卡加载完成(HUD 据此更新关卡标题)
signal level_left
signal room_resetting(active: bool)
signal level_completed(id: int)
signal advance_requested  # 完成界面按任意键:重置并进入下一关(末关=重玩)
signal level_reset_requested  # 暂停菜单"重新开始本关":仅重置当前关,不推进
