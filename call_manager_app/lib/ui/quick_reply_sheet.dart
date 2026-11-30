import 'package:flutter/material.dart';

/// Réponses rapides proposées quand on refuse un appel,
/// comme sur un vrai téléphone.
const List<String> quickReplies = [
  'Je ne peux pas répondre, je te rappelle dans 5 minutes.',
  'Je suis en réunion, je te rappelle plus tard.',
  'Je suis en voiture, je te rappelle dès que possible.',
  "Peux-tu m'envoyer un message ?",
];

/// Affiche la liste des réponses rapides en bas de l'écran.
/// Renvoie le texte choisi, ou null si l'utilisateur annule.
Future<String?> showQuickReplies(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Refuser avec un message',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final text in quickReplies)
            ListTile(
              leading: const Icon(Icons.message_outlined),
              title: Text(text),
              onTap: () => Navigator.pop(sheetContext, text),
            ),
          ListTile(
            leading: const Icon(Icons.edit),
            title: const Text('Écrire un message…'),
            onTap: () async {
              final custom = await _askCustomMessage(sheetContext);
              if (sheetContext.mounted) Navigator.pop(sheetContext, custom);
            },
          ),
        ],
      ),
    ),
  );
}

/// Petite fenêtre pour taper un message personnalisé.
Future<String?> _askCustomMessage(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Message personnalisé'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Votre message'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
          child: const Text('Envoyer'),
        ),
      ],
    ),
  );
}