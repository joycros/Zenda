// The English "Physics Department" sample workspace that Zenda adds on the
// first launch. It shows headings, lists, todos, toggles, tables, quotes and
// callouts.
import 'package:appflowy/plugins/document/presentation/editor_plugins/plugins.dart';
import 'package:appflowy/zenda/seed/zenda_workspace_setup.dart';
import 'package:appflowy_editor/appflowy_editor.dart' hide quoteNode;
import 'package:flutter/widgets.dart';

const kPhysicsWorkspaceName = 'Physics Department';
const kPhysicsFavorites = {'Physical Constants', "Maxwell's Equations"};

Node _h(int level, String text) => headingNode(level: level, text: text);
Node _p(String text) => paragraphNode(text: text);
Node _rich(List<(String, bool)> parts) {
  final delta = Delta();
  for (final (text, bold) in parts) {
    delta.insert(text, attributes: bold ? {'bold': true} : null);
  }
  return paragraphNode(delta: delta);
}

Node _b(String text, {List<Node> children = const []}) =>
    bulletedListNode(text: text, children: children);
Node _n(String text) => numberedListNode(delta: Delta()..insert(text));
Node _todo(String text, {bool done = false}) =>
    todoListNode(checked: done, text: text);
Node _toggle(String text, List<Node> children) =>
    toggleListBlockNode(text: text, children: children);
Node _callout(String text) => calloutNode(delta: Delta()..insert(text));
Node _quote(String text) => quoteNode(delta: Delta()..insert(text));
/// A table that fits the screen width (no column cut off at the right).
Node _table(List<List<String>> rows, {List<double>? ratios}) {
  final columns = rows.first.length;
  final shares = ratios ?? List.filled(columns, 1.0);
  final total = shares.fold<double>(0, (a, b) => a + b);
  final width = _tableWidth();
  final node = createSimpleTableBlockNode(
    columnCount: columns,
    rowCount: rows.length,
    contentBuilder: (r, c) => rows[r][c],
  );
  node.updateAttributes({
    SimpleTableBlockKeys.columnWidths: {
      for (var i = 0; i < columns; i++)
        '$i': (width * shares[i] / total).floorToDouble(),
    },
  });
  return node;
}

/// Width the editor gives a table on this phone (screen minus margins).
double _tableWidth() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return 320;
  final view = views.first;
  final screen = view.physicalSize.width / view.devicePixelRatio;
  if (screen <= 0) return 320;
  return (screen - 60).clamp(260.0, 560.0);
}

final physicsSeed = <ZSeedSpace>[
  ZSeedSpace('Courses', [
    ZSeedPage(
        'Classical Mechanics',
        () => [
              _h(2, 'PHYS 101 · Classical Mechanics'),
              _rich([
                ('Lecturer: ', true),
                ('Prof. A. Lindqvist · Mon & Wed 10:00 · Room B-204', false),
              ]),
              _h(3, "Newton's laws"),
              _n('A body stays at rest or in uniform motion unless a net force acts on it.'),
              _n('F = m·a: the net force equals mass times acceleration.'),
              _n('Every action has an equal and opposite reaction.'),
              _h(3, 'Key formulas'),
              _toggle('Kinematics (constant acceleration)', [
                _p('v = v₀ + a·t'),
                _p('x = x₀ + v₀·t + ½·a·t²'),
                _p('v² = v₀² + 2·a·(x − x₀)'),
              ]),
              _toggle('Work and energy', [
                _p('W = F·d·cos θ'),
                _p('Kinetic energy: K = ½·m·v²'),
                _p('Potential energy (gravity): U = m·g·h'),
              ]),
              _toggle('Momentum', [
                _p('p = m·v'),
                _p('Impulse: J = F·Δt = Δp'),
              ]),
              _callout(
                  'Tip: draw a free-body diagram before writing any equation.'),
              _h(3, 'Reading'),
              _b('Chapter 2: Motion along a straight line'),
              _b('Chapter 4: Force and motion'),
              _b('Chapter 7: Kinetic energy and work'),
            ]),
    ZSeedPage(
      'Electromagnetism',
      () => [
        _h(2, 'PHYS 201 · Electromagnetism'),
        _p('Electric and magnetic fields, circuits and electromagnetic waves.'),
        _h(3, 'Topics'),
        _b('Electric charge and Coulomb\'s law', children: [
          _b('F = k·q₁·q₂ / r²'),
        ]),
        _b('Electric fields and Gauss\'s law'),
        _b('Capacitance and DC circuits'),
        _b('Magnetic fields and induction'),
        _b("Maxwell's equations (see the sub page)"),
        _callout('Units: charge in coulombs (C), field in N/C or V/m.'),
      ],
      children: [
        ZSeedPage(
            "Maxwell's Equations",
            () => [
                  _h(2, "Maxwell's Equations"),
                  _p('Four equations describe all classical electromagnetism.'),
                  _table([
                    ['Law', 'Integral form', 'Meaning'],
                    ["Gauss", '∮E·dA = Q/ε₀', 'Charges create electric fields'],
                    ['Gauss (magnetism)', '∮B·dA = 0', 'No magnetic monopoles'],
                    ['Faraday', '∮E·dl = −dΦB/dt', 'Changing B creates E'],
                    [
                      'Ampère–Maxwell',
                      '∮B·dl = μ₀I + μ₀ε₀ dΦE/dt',
                      'Currents and changing E create B'
                    ],
                  ], ratios: [0.27, 0.36, 0.37]),
                  _quote(
                      'Light is an electromagnetic wave travelling at c = 1/√(μ₀ε₀).'),
                ]),
      ],
    ),
    ZSeedPage(
        'Quantum Mechanics',
        () => [
              _h(2, 'PHYS 301 · Quantum Mechanics'),
              _h(3, 'Core ideas'),
              _b('Wave–particle duality: λ = h / p'),
              _b('The wave function ψ holds everything we can know about a system'),
              _b('|ψ|² is a probability density'),
              _b('Uncertainty: Δx·Δp ≥ ħ/2'),
              _toggle('Schrödinger equation', [
                _p('iħ ∂ψ/∂t = Ĥψ'),
                _p('Time independent: Ĥψ = Eψ'),
              ]),
              _toggle('Particle in a box', [
                _p('Eₙ = n²·h² / (8·m·L²), n = 1, 2, 3 …'),
              ]),
              _callout('Office hours: Thursday 14:00–16:00, Room C-112.'),
            ]),
    ZSeedPage(
        'Thermodynamics',
        () => [
              _h(2, 'PHYS 202 · Thermodynamics'),
              _h(3, 'The laws'),
              _n('Zeroth: two systems in equilibrium with a third are in equilibrium with each other.'),
              _n('First: ΔU = Q − W (energy is conserved).'),
              _n('Second: the entropy of an isolated system never decreases.'),
              _n('Third: entropy approaches a constant as T → 0 K.'),
              _h(3, 'Ideal gas'),
              _p('p·V = n·R·T'),
              _toggle('Carnot efficiency', [
                _p('η = 1 − T_cold / T_hot'),
              ]),
            ]),
  ]),
  ZSeedSpace('Labs', [
    ZSeedPage(
        'Lab Reports',
        () => [
              _h(2, 'Lab report template'),
              _p('Copy this page for every experiment.'),
              _h(3, '1. Aim'),
              _p('What do you want to measure or show?'),
              _h(3, '2. Equipment'),
              _b('…'),
              _h(3, '3. Method'),
              _n('…'),
              _h(3, '4. Results'),
              _table([
                ['Trial', 'Measured', 'Uncertainty'],
                ['1', '', ''],
                ['2', '', ''],
                ['3', '', ''],
              ]),
              _h(3, '5. Conclusion'),
              _callout(
                  'Always state the uncertainty and compare with the expected value.'),
            ]),
  ]),
  ZSeedSpace('Reference', [
    ZSeedPage(
        'Physical Constants',
        () => [
              _h(2, 'Physical constants'),
              _table([
                ['Constant', 'Symbol', 'Value'],
                ['Speed of light', 'c', '2.998 × 10⁸ m/s'],
                ['Planck constant', 'h', '6.626 × 10⁻³⁴ J·s'],
                ['Gravitational constant', 'G', '6.674 × 10⁻¹¹ N·m²/kg²'],
                ['Elementary charge', 'e', '1.602 × 10⁻¹⁹ C'],
                ['Electron mass', 'mₑ', '9.109 × 10⁻³¹ kg'],
                ['Boltzmann constant', 'k_B', '1.381 × 10⁻²³ J/K'],
                ['Avogadro number', 'N_A', '6.022 × 10²³ 1/mol'],
                ['Vacuum permittivity', 'ε₀', '8.854 × 10⁻¹² F/m'],
              ], ratios: [0.37, 0.19, 0.44]),
              _callout('g = 9.81 m/s² near the surface of the Earth.'),
            ]),
  ]),
  ZSeedSpace('Exams', [
    ZSeedPage(
        'Exam Checklist',
        () => [
              _h(2, 'Midterm checklist'),
              _todo('Review lecture notes, weeks 1–6', done: true),
              _todo('Redo problem sets 1–4', done: true),
              _todo('Make a formula sheet'),
              _todo('Solve two past papers'),
              _todo('Ask about question 3 in office hours'),
              _h(3, 'Exam days'),
              _b('Classical Mechanics: Monday 09:00'),
              _b('Electromagnetism: Wednesday 13:00'),
              _b('Thermodynamics: Friday 10:00'),
              _callout('Bring a calculator and a photo ID.'),
            ]),
  ]),
];
