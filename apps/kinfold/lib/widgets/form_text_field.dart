import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A [TextFormField] whose error message goes as soon as something is
/// typed in it.
///
/// Errors are shown when the form is checked (on Save). Left in place
/// while the person corrects the box, a red "Please fill this in" under a
/// box that now has text looks as if the answer was not accepted. The
/// field is checked again only when the form next is.
class FormTextField extends StatefulWidget {
  const FormTextField({
    super.key,
    required this.controller,
    required this.decoration,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final TextEditingController controller;
  final InputDecoration decoration;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;

  @override
  State<FormTextField> createState() => _FormTextFieldState();
}

class _FormTextFieldState extends State<FormTextField> {
  final _field = GlobalKey<FormFieldState<String>>();

  /// True while the error is being cleared: the check then passes.
  var _clearing = false;

  void _changed(String _) {
    final field = _field.currentState;
    if (field == null || !field.hasError) return;
    // A form field's error can only be changed by checking it again, so
    // check it once with a validator that lets anything through.
    _clearing = true;
    try {
      field.validate();
    } finally {
      _clearing = false;
    }
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    key: _field,
    controller: widget.controller,
    decoration: widget.decoration,
    validator: (v) => _clearing ? null : widget.validator?.call(v),
    onChanged: _changed,
    keyboardType: widget.keyboardType,
    maxLines: widget.maxLines,
    inputFormatters: widget.inputFormatters,
    textCapitalization: widget.textCapitalization,
  );
}

/// After [form] has been checked and found wanting, scrolls the first box
/// with an error into view, so the message is seen. Save is often at the
/// bottom of a long form, far below the box that needs filling in.
void showFirstError(GlobalKey<FormState> form) {
  final context = form.currentContext;
  if (context == null) return;
  FormFieldState<Object?>? first;
  void visit(Element element) {
    if (first != null) return;
    if (element case StatefulElement(state: final FormFieldState<Object?> field)
        when field.hasError) {
      first = field;
      return;
    }
    element.visitChildren(visit);
  }

  context.visitChildElements(visit);
  final field = first;
  if (field == null) return;
  Scrollable.ensureVisible(
    field.context,
    // A little space above, so the box's label shows too.
    alignment: 0.1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 300),
  );
}
