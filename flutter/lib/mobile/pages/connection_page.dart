import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/connection_page_title.dart';
import 'package:flutter_hbb/desktop/widgets/home_colors.dart';
import 'package:flutter_hbb/desktop/widgets/workspace.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_hbb/models/peer_model.dart';

import '../../common.dart';
import '../../common/widgets/peer_tab_page.dart';
import '../../common/widgets/autocomplete.dart';
import '../../consts.dart';
import '../../models/model.dart';
import '../../models/platform_model.dart';
import 'home_page.dart';

/// Connection page for connecting to a remote peer.
class ConnectionPage extends StatefulWidget implements PageShape {
  ConnectionPage({Key? key, required this.appBarActions}) : super(key: key);

  @override
  final icon = const Icon(Icons.connected_tv_rounded);

  @override
  final title = translate("Connection");

  @override
  final List<Widget> appBarActions;

  @override
  State<ConnectionPage> createState() => _ConnectionPageState();
}

/// State for the connection page.
class _ConnectionPageState extends State<ConnectionPage> {
  /// Controller for the id input bar.
  final _idController = IDTextEditingController();
  final RxBool _idEmpty = true.obs;
  final RxBool _idFocused = false.obs;

  final FocusNode _idFocusNode = FocusNode();
  final TextEditingController _idEditingController = TextEditingController();

  final AllPeersLoader _allPeersLoader = AllPeersLoader();

  StreamSubscription? _uniLinksSubscription;

  // https://github.com/flutter/flutter/issues/157244
  Iterable<Peer> _autocompleteOpts = [];

  _ConnectionPageState() {
    if (!isWeb) _uniLinksSubscription = listenUniLinks();
    _idController.addListener(() {
      _idEmpty.value = _idController.text.isEmpty;
    });
    Get.put<IDTextEditingController>(_idController);
  }

  @override
  void initState() {
    super.initState();
    _allPeersLoader.init(setState);
    _idFocusNode.addListener(onFocusChanged);
    if (_idController.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final lastRemoteId = await bind.mainGetLastRemoteId();
        if (lastRemoteId != _idController.id) {
          setState(() {
            _idController.id = lastRemoteId;
          });
        }
      });
    }
    Get.put<TextEditingController>(_idEditingController);
  }

  @override
  Widget build(BuildContext context) {
    Provider.of<FfiModel>(context);
    final colors = HomeColors.of(context);
    return CustomScrollView(
      slivers: [
        SliverList(
            delegate: SliverChildListDelegate([
          if (!bind.isCustomClient() && !isIOS)
            Obx(() => _buildUpdateUI(stateGlobal.updateUrl.value)),
          _buildRemoteIDTextField(),
        ])),
        SliverFillRemaining(
          hasScrollBody: true,
          child: Container(
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: colors.line, width: 0.6),
            ),
            child: PeerTabPage(),
          ),
        )
      ],
    ).marginOnly(top: 4, left: 12, right: 12);
  }

  /// Callback for the connect button.
  /// Connects to the selected peer.
  void onConnect() {
    var id = _idController.id;
    connect(context, id);
  }

  void onFocusChanged() {
    _idFocused.value = _idFocusNode.hasFocus;
    _idEmpty.value = _idEditingController.text.isEmpty;
    if (_idFocusNode.hasFocus) {
      if (_allPeersLoader.needLoad) {
        _allPeersLoader.getAllPeers();
      }

      final textLength = _idEditingController.value.text.length;
      // Select all to facilitate removing text, just following the behavior of address input of chrome.
      _idEditingController.selection =
          TextSelection(baseOffset: 0, extentOffset: textLength);
    }
  }

  /// UI for software update.
  /// If _updateUrl] is not empty, shows a button to update the software.
  Widget _buildUpdateUI(String updateUrl) {
    if (updateUrl.isEmpty) return const SizedBox.shrink();
    final colors = HomeColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressScale(
        pressedScaleX: 1.015,
        pressedScaleY: 0.96,
        child: Material(
          color: colors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: colors.line, width: 0.8),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final url = 'https://github.com/Remlay/remlay/releases';
              await launchUrl(Uri.parse(url));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.notifications_none_rounded,
                      size: 16, color: colors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      translate('Download new version'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded,
                      size: 16, color: colors.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// UI for the remote ID TextField.
  /// Search for a peer and connect to it if the id exists.
  Widget _buildRemoteIDTextField() {
    final colors = HomeColors.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: colors.line, width: 0.8),
    );
    final w = SizedBox(
      height: 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: RawAutocomplete<Peer>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text == '') {
                  _autocompleteOpts = const Iterable<Peer>.empty();
                } else if (_allPeersLoader.peers.isEmpty &&
                    !_allPeersLoader.isPeersLoaded) {
                  Peer emptyPeer = Peer(
                    id: '',
                    username: '',
                    hostname: '',
                    alias: '',
                    platform: '',
                    tags: [],
                    hash: '',
                    password: '',
                    forceAlwaysRelay: false,
                    rdpPort: '',
                    rdpUsername: '',
                    loginName: '',
                    device_group_name: '',
                    note: '',
                  );
                  _autocompleteOpts = [emptyPeer];
                } else {
                  String textWithoutSpaces =
                      textEditingValue.text.replaceAll(" ", "");
                  if (int.tryParse(textWithoutSpaces) != null) {
                    textEditingValue = TextEditingValue(
                      text: textWithoutSpaces,
                      selection: textEditingValue.selection,
                    );
                  }
                  String textToFind = textEditingValue.text.toLowerCase();

                  _autocompleteOpts = _allPeersLoader.peers
                      .where((peer) =>
                          peer.id.toLowerCase().contains(textToFind) ||
                          peer.username.toLowerCase().contains(textToFind) ||
                          peer.hostname.toLowerCase().contains(textToFind) ||
                          peer.alias.toLowerCase().contains(textToFind))
                      .toList();
                  _allPeersLoader.queryOnlines(_autocompleteOpts);
                }
                return _autocompleteOpts;
              },
              focusNode: _idFocusNode,
              textEditingController: _idEditingController,
              fieldViewBuilder: (BuildContext context,
                  TextEditingController fieldTextEditingController,
                  FocusNode fieldFocusNode,
                  VoidCallback onFieldSubmitted) {
                updateTextAndPreserveSelection(
                    fieldTextEditingController, _idController.text);
                return Obx(() => TextField(
                      controller: fieldTextEditingController,
                      focusNode: fieldFocusNode,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.visiblePassword,
                      maxLines: 1,
                      textAlignVertical: TextAlignVertical.center,
                      cursorColor: colors.accent,
                      onChanged: (String text) {
                        _idController.id = text;
                      },
                      style: TextStyle(
                        fontFamily: 'WorkSans',
                        fontWeight: FontWeight.w600,
                        fontSize: 17,
                        height: 1.3,
                        letterSpacing: 0.6,
                        color: colors.text,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        constraints: const BoxConstraints.tightFor(height: 48),
                        filled: true,
                        fillColor: colors.card,
                        prefixIconConstraints:
                            const BoxConstraints.tightFor(width: 42, height: 48),
                        prefixIcon: AnimatedScale(
                          scale: _idFocused.value ? 1.12 : 1,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 150),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.desktop_windows_outlined,
                            size: 18,
                            color:
                                _idFocused.value ? colors.accent : colors.muted,
                          ),
                        ),
                        suffixIcon: _idEmpty.value
                            ? null
                            : IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                    width: 34, height: 34),
                                onPressed: () {
                                  setState(() {
                                    _idController.clear();
                                  });
                                },
                                icon: Icon(Icons.close_rounded,
                                    size: 16, color: colors.muted),
                              ),
                        hintText:
                            _idFocused.value ? null : translate('Enter Remote ID'),
                        hintStyle: TextStyle(
                          fontSize: 14.5,
                          letterSpacing: 0,
                          color: colors.muted,
                        ),
                        enabledBorder: border,
                        focusedBorder: border.copyWith(
                          borderSide: BorderSide(
                              color: colors.accent.withOpacity(0.65),
                              width: 1.2),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 0),
                      ),
                      inputFormatters: [IDTextInputFormatter()],
                      onSubmitted: (_) {
                        onConnect();
                      },
                    ));
              },
              onSelected: (option) {
                setState(() {
                  _idController.id = option.id;
                  FocusScope.of(context).unfocus();
                });
              },
              optionsViewBuilder: (BuildContext context,
                  AutocompleteOnSelected<Peer> onSelected,
                  Iterable<Peer> options) {
                options = _autocompleteOpts;
                double maxHeight = options.length * 50;
                if (options.length == 1) {
                  maxHeight = 52;
                } else if (options.length == 3) {
                  maxHeight = 146;
                } else if (options.length == 4) {
                  maxHeight = 193;
                }
                maxHeight = maxHeight.clamp(0, 200);
                return Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ScalePopIn(
                        alignment: Alignment.topLeft,
                        child: Material(
                          color: colors.card,
                          elevation: 6,
                          shadowColor: Colors.black38,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: colors.line, width: 0.8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxHeight: maxHeight,
                              maxWidth: 320,
                            ),
                            child: _allPeersLoader.peers.isEmpty &&
                                    !_allPeersLoader.isPeersLoaded
                                ? const SizedBox(
                                    height: 80,
                                    child: Center(
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                  )
                                : ListView(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 4),
                                    children: options
                                        .map((peer) => AutocompletePeerTile(
                                            onSelect: () => onSelected(peer),
                                            peer: peer))
                                        .toList(),
                                  ),
                          ),
                        ),
                      ),
                    ));
              },
            ),
          ),
          const SizedBox(width: 8),
          PressScale(
            pressedScaleX: 1.03,
            pressedScaleY: 0.92,
            child: Material(
              color: colors.accent,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: onConnect,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_forward_rounded,
                          color: colors.onAccent, size: 19),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final child = Column(children: [
      if (isWebDesktop)
        getConnectionPageTitle(context, true)
            .marginOnly(bottom: 10, top: 15, left: 12),
      w
    ]);
    return Align(
        alignment: Alignment.topCenter,
        child: Container(constraints: kMobilePageConstraints, child: child));
  }

  @override
  void dispose() {
    _uniLinksSubscription?.cancel();
    _idController.dispose();
    _idFocusNode.removeListener(onFocusChanged);
    _allPeersLoader.clear();
    _idFocusNode.dispose();
    _idEditingController.dispose();
    if (Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    if (Get.isRegistered<TextEditingController>()) {
      Get.delete<TextEditingController>();
    }
    super.dispose();
  }
}
