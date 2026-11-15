import 'package:flutter/material.dart';

/// Un [IndexedStack] qui recharge l'onglet quand on le sélectionne.
///
/// Chaque page charge ses données dans `initState`. Avec un [IndexedStack]
/// classique, toutes les pages restent montées et gardent donc des données
/// obsolètes après une modification faite dans un autre onglet (par exemple
/// une classe créée après l'ouverture de la page Étudiants).
///
/// Ce widget conserve l'état des onglets non sélectionnés, mais recrée l'état
/// de l'onglet choisi à chaque changement d'onglet : son `initState` s'exécute
/// de nouveau et les données sont rechargées depuis Supabase.
class RefreshableIndexedStack extends StatefulWidget {
  const RefreshableIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<RefreshableIndexedStack> createState() =>
      _RefreshableIndexedStackState();
}

class _RefreshableIndexedStackState extends State<RefreshableIndexedStack> {
  late List<int> _versions;

  @override
  void initState() {
    super.initState();
    _versions = List<int>.filled(widget.children.length, 0);
  }

  @override
  void didUpdateWidget(covariant RefreshableIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_versions.length != widget.children.length) {
      _versions = List<int>.filled(widget.children.length, 0);
    }
    if (widget.index != oldWidget.index) {
      _versions[widget.index]++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          KeyedSubtree(
            key: ValueKey('tab-$i-${_versions[i]}'),
            child: widget.children[i],
          ),
      ],
    );
  }
}
