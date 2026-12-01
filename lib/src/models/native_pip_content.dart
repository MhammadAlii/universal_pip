import 'package:flutter/widgets.dart';

import 'pip_participant.dart';

enum NativePipContentType { videoPlayer, videoCall }

class NativePipContent {
  const NativePipContent._({
    required this.type,
    this.playerRenderer,
    this.playerBuilder,
    this.posterUrl,
    this.title,
    this.subtitle,
    this.iosVideoUrl,
    this.videoCallBackgroundColor,
    this.videoCallFallbackBackgroundColor,
    this.videoCallProfileBackgroundColor,
    this.iosVideoCallPreferredContentSize,
    this.iosVideoCallLocalPreviewWidthRatio,
    this.desktopReturnLabel,
    this.desktopHangUpLabel,
    this.desktopStopPresentingLabel,
    this.desktopMinimizeLabel,
    this.participants = const [],
  });

  factory NativePipContent.videoPlayer({
    Object? playerRenderer,
    WidgetBuilder? playerBuilder,
    String? posterUrl,
    String? title,
    String? subtitle,
    String? iosVideoUrl,
  }) {
    return NativePipContent._(
      type: NativePipContentType.videoPlayer,
      playerRenderer: playerRenderer,
      playerBuilder: playerBuilder,
      posterUrl: posterUrl,
      title: title,
      subtitle: subtitle,
      iosVideoUrl: iosVideoUrl,
    );
  }

  factory NativePipContent.videoCall({
    required List<PipParticipant> participants,
    Color? backgroundColor,
    Color? fallbackBackgroundColor,
    Color? profileBackgroundColor,
    Size? iosPreferredContentSize,
    double? iosLocalPreviewWidthRatio,
    String? desktopReturnLabel,
    String? desktopHangUpLabel,
    String? desktopStopPresentingLabel,
    String? desktopMinimizeLabel,
  }) {
    return NativePipContent._(
      type: NativePipContentType.videoCall,
      participants: List.unmodifiable(participants),
      videoCallBackgroundColor: backgroundColor,
      videoCallFallbackBackgroundColor: fallbackBackgroundColor,
      videoCallProfileBackgroundColor: profileBackgroundColor,
      iosVideoCallPreferredContentSize: iosPreferredContentSize,
      iosVideoCallLocalPreviewWidthRatio: iosLocalPreviewWidthRatio,
      desktopReturnLabel: desktopReturnLabel,
      desktopHangUpLabel: desktopHangUpLabel,
      desktopStopPresentingLabel: desktopStopPresentingLabel,
      desktopMinimizeLabel: desktopMinimizeLabel,
    );
  }

  final NativePipContentType type;
  final Object? playerRenderer;
  final WidgetBuilder? playerBuilder;
  final String? posterUrl;
  final String? title;
  final String? subtitle;
  final String? iosVideoUrl;
  final Color? videoCallBackgroundColor;
  final Color? videoCallFallbackBackgroundColor;
  final Color? videoCallProfileBackgroundColor;
  final Size? iosVideoCallPreferredContentSize;
  final double? iosVideoCallLocalPreviewWidthRatio;

  final String? desktopReturnLabel;
  final String? desktopHangUpLabel;

  final String? desktopStopPresentingLabel;

  final String? desktopMinimizeLabel;
  final List<PipParticipant> participants;
}
