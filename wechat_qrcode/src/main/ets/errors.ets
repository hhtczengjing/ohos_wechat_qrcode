export class WeChatQrError extends Error {
  code: number;

  constructor(code: number, message: string) {
    super(message);
    this.name = 'WeChatQrError';
    this.code = code;
  }
}

export class QrErrorCode {
  static readonly INVALID_ARGUMENT = 10001;
  static readonly NOT_INITIALIZED = 10002;
  static readonly INIT_MODEL_FAILED = 10003;
  static readonly UNSUPPORTED_FORMAT = 10004;
  static readonly PIXEL_MAP_READ_FAILED = 10005;
  static readonly DECODE_FAILED = 10006;
}
