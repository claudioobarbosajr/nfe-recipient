unit UPasswordUtil;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils;

type

  { TPasswordUtil }

  TPasswordUtil = class
  private
    class procedure Check(AStatus: LongInt);
    class function DeriveKey(const APassword: String; const ASalt: TBytes; AIterations: Integer): TBytes;
    class function ToHex(const ABytes: TBytes): String;
    class function FromHex(const AText: String): TBytes;
  public
    class function HashPassword(const APassword: String): String;
    class function IsPasswordOf(const APassword, AHash: String): Boolean;
  end;

implementation

uses
  Windows;

const
  ITERATIONS = 200000;
  MAX_ITERATIONS = 10000000;
  SALT_SIZE = 16;
  KEY_SIZE = 32;

  BCRYPT_ALG_HANDLE_HMAC_FLAG = 8;
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = 2;

function BCryptOpenAlgorithmProvider(out AHandle: Pointer; AName, AProvider: PWideChar; AFlags: ULONG): LongInt; stdcall; external 'bcrypt.dll';
function BCryptCloseAlgorithmProvider(AHandle: Pointer; AFlags: ULONG): LongInt; stdcall; external 'bcrypt.dll';
function BCryptGenRandom(AHandle: Pointer; ABuffer: PByte; ASize, AFlags: ULONG): LongInt; stdcall; external 'bcrypt.dll';
function BCryptDeriveKeyPBKDF2(AHandle: Pointer; APassword: PByte; APasswordSize: ULONG; ASalt: PByte; ASaltSize: ULONG; AIterations: QWord; AKey: PByte; AKeySize, AFlags: ULONG): LongInt; stdcall; external 'bcrypt.dll';

{ TPasswordUtil }

class procedure TPasswordUtil.Check(AStatus: LongInt);
begin
  if AStatus <> 0 then
  begin
    raise Exception.Create('O Windows não conseguiu proteger a senha de entrada.');
  end;
end;

class function TPasswordUtil.DeriveKey(const APassword: String; const ASalt: TBytes; AIterations: Integer): TBytes;
var
  Handle: Pointer;
begin
  Result:=Nil;
  SetLength(Result, KEY_SIZE);

  Check(BCryptOpenAlgorithmProvider(Handle, 'SHA256', Nil, BCRYPT_ALG_HANDLE_HMAC_FLAG));
  try
    Check(BCryptDeriveKeyPBKDF2(Handle, PByte(PChar(APassword)), Length(APassword), @ASalt[0], Length(ASalt),
      AIterations, @Result[0], KEY_SIZE, 0));
  finally
    BCryptCloseAlgorithmProvider(Handle, 0);
  end;
end;

class function TPasswordUtil.ToHex(const ABytes: TBytes): String;
var
  Value: Byte;
begin
  Result:='';

  for Value in ABytes do
  begin
    Result:=Result + IntToHex(Value, 2);
  end;
end;

class function TPasswordUtil.FromHex(const AText: String): TBytes;
var
  I, Value: Integer;
begin
  Result:=Nil;

  if Odd(Length(AText)) then
  begin
    Exit;
  end;

  SetLength(Result, Length(AText) div 2);

  for I:=0 to High(Result) do
  begin
    if not TryStrToInt('$' + Copy(AText, I * 2 + 1, 2), Value) then
    begin
      Result:=Nil;

      Exit;
    end;

    Result[I]:=Value;
  end;
end;

class function TPasswordUtil.HashPassword(const APassword: String): String;
var
  Salt: TBytes;
begin
  Salt:=Nil;
  SetLength(Salt, SALT_SIZE);

  Check(BCryptGenRandom(Nil, @Salt[0], SALT_SIZE, BCRYPT_USE_SYSTEM_PREFERRED_RNG));

  Result:=IntToStr(ITERATIONS) + ':' + ToHex(Salt) + ':' + ToHex(DeriveKey(APassword, Salt, ITERATIONS));
end;

class function TPasswordUtil.IsPasswordOf(const APassword, AHash: String): Boolean;
var
  Parts: TStringArray;
  Salt, Expected, Found: TBytes;
  Count, I, Difference: Integer;
begin
  Result:=False;

  Parts:=AHash.Split([':']);

  if (APassword = '') or (Length(Parts) <> 3) then
  begin
    Exit;
  end;

  Count:=StrToIntDef(Parts[0], 0);
  Salt:=FromHex(Parts[1]);
  Expected:=FromHex(Parts[2]);

  if (Count < 1) or (Count > MAX_ITERATIONS) or (Length(Salt) = 0) or (Length(Expected) <> KEY_SIZE) then
  begin
    Exit;
  end;

  Found:=DeriveKey(APassword, Salt, Count);
  Difference:=0;

  for I:=0 to KEY_SIZE-1 do
  begin
    Difference:=Difference or (Found[I] xor Expected[I]);
  end;

  Result:=Difference = 0;
end;

end.
