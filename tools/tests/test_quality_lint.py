"""Focused positive and negative fixtures for source review."""
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from validation import quality, cleanup, api


class QualityLintTests(unittest.TestCase):
    def check(self, code):
        return "\n".join(quality.gd("scripts/ui/panel.gd", code))

    def test_held_save_and_title_buttons(self):
        for panel, callback in (("save_menu", "_accept"), ("save_menu", "self._select.bind(2)"),
                                ("save_menu", "_activate"), ("title_screen", "_activate.bind(button)")):
            path = f"scripts/ui/{panel}.gd"
            with self.subTest(panel=panel, callback=callback):
                bad = f"\tbutton.pressed.connect({callback})"
                self.assertIn("MenuCommands", "\n".join(quality.gd(path, bad)))
                self.assertEqual(quality.gd(path, f"\t_commands.bind_button(button, {callback})"), [])
                self.assertEqual(quality.gd(path, f'var label: String = "{bad.strip()}"'), [])

    def test_style_and_quoted_text(self):
        for code in ("\t var x: int = 1", "var itemID: int", "class_name bad_name", "signal onHit()",
                     "func badName() -> void:", "var x: int = 1;", "var x:int=1", "foo(1,2)", "if x==1:", "return x+1"):
            with self.subTest(code=code):
                self.assertIn("panel.gd:1", self.check(code))
        self.assertEqual(self.check('var title: String = "a;b,c: eval(x) == 0.0"'), "")

    def test_reused_menu_actions_need_a_new_press(self):
        for panel, callback in (("shop_menu", "_activate"), ("shop_menu", "_row_pressed.bind(2)"),
                                ("book_reader_ui", "_on_detail_action"), ("party_panel", "_act.bind(1)"),
                                ("party_panel", "_refund")):
            path = f"scripts/ui/{panel}.gd"
            with self.subTest(panel=panel, callback=callback):
                bad = f"\tbutton.pressed.connect({callback})"
                self.assertIn("MenuCommands", "\n".join(quality.gd(path, bad)))
                self.assertEqual(quality.gd(path, f"\t_commands.bind_button(button, {callback})"), [])
                self.assertEqual(quality.gd(path, f'var title: String = "{bad.strip()}"'), [])
                self.assertEqual(quality.gd("scripts/ui/atlas_index.gd", bad), [])
        self.assertEqual(quality.gd("scripts/ui/book_reader_ui.gd", "close_btn.pressed.connect(_back)"), [])

    def test_loop_cost_nesting_and_exit(self):
        for body in ('load("res://one.tres")', 'FileAccess.open(path, 1)', 'RegEx.new()',
                     'get_tree().get_nodes_in_group("items")'):
            with self.subTest(body=body):
                self.assertIn("loop", self.check("for i: int in 2:\n\t" + body))
        self.assertIn("repeated", self.check('for i: int in 2:\n\tpanel.get_node("HP%d" % i).show()\n'
                                               '\tpanel.get_node("HP%d" % i).hide()'))
        self.assertIn("nesting", self.check("\n".join("\t" * i + "if ready:" for i in range(5))))
        self.assertIn("exit", self.check("while true:\n\tpass"))
        self.assertIn("exit", self.check("while true:\n\tfor i: int in 2:\n\t\tbreak"))
        self.assertEqual(self.check('while true:\n\tif ready:\n\t\tbreak\n\tawait get_tree().process_frame'), "")
        self.assertEqual(self.check("for i: int in 2:\n\tconsume(i)\nload(path)"), "")

    def test_quit_waits_for_audio(self):
        def inspect(code):
            return "\n".join(quality.gd("scripts/main.gd", code))

        close = "func finish() -> void:\n\tget_tree().quit()"
        safe = close.replace("get_tree()", "await sound.drain()\n\tget_tree()")
        self.assertIn("audio", self.check(close))
        self.assertIn("audio", inspect(close.replace("quit()", "quit(0)")))
        self.assertIn("audio", inspect(safe.replace("await ", "")))
        self.assertIn("audio", inspect(safe + "\n" + close.replace("finish", "other")))
        self.assertEqual(inspect(safe), "")
        self.assertEqual(quality.gd("autoload/data_manager.gd", "get_tree().quit(1)"), [])
        self.assertEqual(quality.gd("tests/replay.gd", close), [])
        self.assertEqual(self.check('print("get_tree().quit()")'), "")

    def test_build_detached_children_at_ready_time(self):
        for declaration in ("var grid := GridContainer.new()", "var grid: GridContainer = GridContainer.new()"):
            ready = "\nfunc _ready() -> void:\n\tpanel.add_child(grid)\n"
            self.assertIn("orphan", self.check(declaration + ready))
            self.assertEqual(self.check("@onready " + declaration + ready), "")
            self.assertEqual(self.check(declaration + ready.replace("_ready", "_init")), "")
            self.assertEqual(self.check(declaration + ready.replace("(grid)", "(icon)")), "")
            self.assertEqual(self.check(declaration + ready.replace("panel.add_child(grid)", 'print("panel.add_child(grid)")')), "")
        self.assertEqual(self.check("func _ready() -> void:\n\tvar label := Label.new()\n\tadd_child(label)"), "")

    def test_button_inherits_fonts_before_shaping_a_caption(self):
        for declaration in ("var entry := Button.new()", "var entry: Button = Button.new()"):
            start = f"func row() -> void:\n\t{declaration}\n"
            title = '\tentry.text = "旅团任务"\n'
            parent = "\tlist.add_child(entry)\n"
            self.assertIn("inherit the theme", self.check(start + title + parent))
            self.assertEqual(self.check(start + parent + title), "")
            self.assertEqual(self.check(start + "func other(entry: Button) -> void:\n" + title), "")
            self.assertIn("inherit the theme", self.check(start + '\tentry.set_text(name)\n' + parent))
            self.assertEqual(self.check(start + "\tentry.disabled = true\n" + parent + title), "")
        self.assertEqual(self.check("var entry := Label.new()\nentry.text = caption"), "")

    def test_simulated_movement_must_span_a_physics_step(self):
        def check(text):
            return quality.gd("tests/integration/walk.gd", text)
        for release in ("Input.action_release(keys[0])", "release()"):
            code = f"Input.action_press(keys[0])\nawait get_tree().physics_frame\n{release}"
            self.assertIn("physics", str(check(code)))
            self.assertEqual(check(code.replace("await", "await get_tree().physics_frame\nawait")), [])
        self.assertEqual(check("Input.action_press(keys[0])\nawait _frames()\nrelease()"), [])

    def test_security_redacts_values_and_checks_both_languages(self):
        for inspect in (self.check, lambda text: str(quality.python("tools/demo.py", text))):
            for statement in ('api_key = "fixture-value"', 'eval(user_input)'):
                message = inspect(statement)
                self.assertIn("Security", message)
                self.assertNotIn("fixture-value", message)
        self.assertIn("Security", self.check('const PASSWORD: String = "test-only"'))
        self.assertIn("Security", self.check('pattern.compile("(a+)+$")'))
        self.assertIn("Security", str(quality.python("sample.py", 're.search(r"(.*)*", data)')))
        self.assertIn("Security", str(quality.python("sample.py", 'exec(code)')))
        self.assertEqual(quality.python("sample.py", 'key = "eval()"\npassword = os.getenv("PASSWORD")\n'
                                        're.match(r"([a-z]+)-([0-9]+)", text)'), [])
        self.assertEqual(self.check('var password: String = OS.get_environment("PASSWORD")'), "")

    def test_nullability_deprecated_and_numeric_types(self):
        for code in ('get_node_or_null("Hero").hide()', "var count: int = null", 'var mode: bool = "false"',
                     'var power: int = 1.25', 'var pos: Vector2 = null', 'if amount == 0.1:', 'if 0.5 != amount:',
                     "var actor: KinematicBody2D", "yield(self, signal_name)", "scene.instance()"):
            with self.subTest(code=code):
                self.assertTrue(self.check(code))
        for code in ('var hero: Node = get_node_or_null("Hero")', 'if is_equal_approx(amount, 0.5):',
                     'var target: Object = null', 'if count == 2:', 'var index: int = int(1.25)'):
            self.assertEqual(self.check(code), "")

    def test_unchecked_io_results(self):
        for code in ("reload_all()", "DataManager.reload_all()", "stream.store_string(text)",
                     "writer.file.store_buffer(bytes)", "log.store_line(message)"):
            with self.subTest(code=code):
                self.assertIn("result", self.check(code))
        for code in ("var issue: String = DataManager.reload_all()", "if not file.store_string(text):",
                     "return sink.store_buffer(data)", 'var line: String = "reload_all()"'):
            self.assertEqual(self.check(code), "")

    def test_float_variables_and_dead_constants(self):
        self.assertIn("float equality", self.check("func cmp(a: float, b: float) -> bool:\n\treturn a == b"))
        self.assertEqual(self.check("func cmp(a: int, b: int) -> bool:\n\treturn a == b"), "")
        self.assertEqual(self.check("if start:\n\tvar x: float = 0.0\nfor x: int in 2:\n\tif x == 0:"), "")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            files = {"scripts/core/constants.gd": "const HERO := 1\nconst OLD := 2",
                     "scripts/main.gd": 'var n: int = GameConstants.HERO\nvar s: String = "GameConstants.OLD"',
                     "tests/unit/test_old.gd": "var n: int = GameConstants.OLD"}
            for name, body in files.items():
                (root / name).parent.mkdir(parents=True, exist_ok=True)
                (root / name).write_text(body)
            issues = quality.check_project(root, set(files))
            self.assertEqual(len(issues), 1)
            self.assertIn("constants.gd:2: unused GameConstants.OLD", issues[0])

    def test_event_bus_requires_both_routes(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "autoload").mkdir()
            (root / "autoload/event_bus.gd").write_text("signal arrived()")
            files = {"autoload/event_bus.gd", "main.gd"}
            (root / "main.gd").write_text("EventBus.arrived.emit()")
            self.assertIn("arrived", str(quality.check_project(root, files)))
            (root / "main.gd").write_text("EventBus.arrived.connect(show)\nEventBus.arrived.emit()")
            self.assertEqual(quality.check_project(root, files), [])

    def test_core_module_requires_api_registration(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            core = root / "scripts/core"
            core.mkdir(parents=True)
            module = core / "unlisted.gd"
            module.write_text("class_name Unlisted\nstatic func read() -> int:\n\treturn 1")
            self.assertIn("scripts/core/unlisted.gd", str(api.check(root)))

    def test_action_requests_have_one_owner_in_the_game(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            files = {"autoload/event_bus.gd": "signal read_requested()\nsignal reading_started()",
                     "scripts/request.gd": "EventBus.read_requested.emit()\nEventBus.reading_started.connect(draw)",
                     "scripts/book.gd": "EventBus.read_requested.connect(open)\nEventBus.reading_started.emit()",
                     "scripts/sound.gd": "EventBus.reading_started.connect(play)",
                     "map_editor/editor.gd": "EventBus.read_requested.connect(preview)"}
            for path, code in files.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_text(code)
            self.assertEqual(quality.check_project(root, set(files)), [])
            (root / "scripts/sound.gd").write_text("EventBus.read_requested.connect(play)")
            self.assertIn("read_requested", str(quality.check_project(root, set(files))))

    def test_public_api_design(self):
        for code in ('func load_data(source: = 3) -> bool:', 'static var value = 1',
                     'func get_data(input: int,\n\tbad) -> int:', 'func find_item(id: String) -> void:\nfunc find_item() -> void:'):
            with self.subTest(code=code), self.assertRaises(ValueError):
                api.signatures(code)
        self.assertEqual(api.signatures("static var total: int = 0"), ["static var total: int"])

    def test_media_review_routes(self):
        for name, proof in (("data/enemies.json", "bestiary.png"), ("scripts/ui/bestiary.gd", "tracks.png"),
                            ("data/skits.json", "report.png"), ("scripts/ui/shop_menu.gd", "smith.png"),
                            ("scripts/battle/battle_ui.gd", "roster.mp4")):
            self.assertIn(proof, str(cleanup.reviews({name})))
