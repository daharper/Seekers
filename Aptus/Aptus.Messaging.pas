{-----------------------------------------------------------------------------------------------------------------------
  Project:     Aptus
  Unit:        Aptus.Messaging
  Author:      David Harper
  License:     MIT
  History:     2026-12-17 Initial version 0.1
  Purpose:     Provides synchronous, in-process notification and messaging primitives.
-----------------------------------------------------------------------------------------------------------------------}

unit Aptus.Messaging;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  System.TypInfo;

type
  /// <summary>Describes a subscriber failure without retaining the original exception.</summary>
  TSubscriberError = record
    /// <summary>The name of the published value type, or an empty string if unavailable.</summary>
    ValueType: string;

    /// <summary>The subscriber's zero-based position in the delivery order for this publication.</summary>
    SubscriberIndex: integer;

    /// <summary>The class name of the raised object, or an empty string if unavailable.</summary>
    ExceptionClass: string;

    /// <summary>The exception message or a description of the failure when no message can be obtained.</summary>
    MessageText: string;

    /// <summary>The captured stack trace, or an empty string if unavailable.</summary>
    StackTrace: string;

    /// <summary>Records the details of a failure and identifies the subscriber that raised it.</summary>
    /// <param name="aException">The raised object, or nil if unavailable.</param>
    /// <param name="aValueType">The name of the published value type.</param>
    /// <param name="aSubscriberIndex">The subscriber's zero-based position in the delivery order.</param>
    class function Create(const aException: TObject; const aValueType: string;
      const aSubscriberIndex: integer): TSubscriberError; static;
  end;

  /// <summary>Reports all subscriber failures in a single exception after delivery finishes.</summary>
  EMulticastInvokeException = class(Exception)
  strict private
    fErrors: TArray<TSubscriberError>;

    function GetCount: integer;

    function GetErrors: TArray<TSubscriberError>;
  public
    /// <summary>Returns the number of subscribers that failed.</summary>
    property Count: integer read GetCount;

    /// <summary>Returns a copy of the subscriber failures in delivery order.</summary>
    property Errors: TArray<TSubscriberError> read GetErrors;

    /// <summary>Creates an exception containing a copy of the supplied failures.</summary>
    /// <param name="aErrors">The failures to report, in delivery order.</param>
    constructor Create(const aErrors: TArray<TSubscriberError>);
  end;

  /// <summary>Receives a published value on the thread that published it.</summary>
  /// <param name="aValue">The value supplied by the publisher.</param>
  TSubscriber<T> = procedure(const aValue: T) of object;

  /// <summary>Delivers each value synchronously to subscribers in registration order.</summary>
  /// <remarks>
  ///   Keep subscribers and values alive until delivery finishes. Concurrent publishers can call the same
  ///   subscriber at the same time.
  /// </remarks>
  TMulticast<T> = class
  strict private
    fLock: TLightweightMREW;
    fSubscribers: TArray<TSubscriber<T>>;

    function GetCount: integer;

    function Snapshot: TArray<TSubscriber<T>>;
  public
    /// <summary>Returns the current number of registered subscribers.</summary>
    property Count: integer read GetCount;

    /// <summary>Registers a method to receive future publications.</summary>
    /// <param name="aSubscriber">The method to call. Nil and duplicate subscriptions are ignored.</param>
    procedure Subscribe(const aSubscriber: TSubscriber<T>);

    /// <summary>
    ///   Removes a method from future publications without cancelling calls in a publication already in progress.
    /// </summary>
    /// <param name="aSubscriber">The registered method to remove. Nil and unknown methods are ignored.</param>
    procedure Unsubscribe(const aSubscriber: TSubscriber<T>);

    /// <summary>
    ///   Calls every subscriber registered at the start of delivery and returns failures in delivery order.
    /// </summary>
    /// <param name="aValue">The value to pass to each subscriber.</param>
    /// <remarks>A failure does not interrupt delivery. An empty result means no subscriber failed.</remarks>
    function Publish(const aValue: T): TArray<TSubscriberError>;

    /// <summary>Calls all subscribers before raising a single exception for any failures.</summary>
    /// <param name="aValue">The value to pass to each subscriber.</param>
    /// <exception cref="EMulticastInvokeException">One or more subscribers raised an exception.</exception>
    procedure PublishRaising(const aValue: T);
  end;

  /// <summary>Provides a creation timestamp for events published through an event bus.</summary>
  TBaseEvent = class
  strict private
    fOccurredAt: TDateTime;
  public
    /// <summary>Returns the UTC date and time when the event was created.</summary>
    property OccurredAt: TDateTime read fOccurredAt;

    /// <summary>Creates an event and records the current UTC time.</summary>
    /// <exception cref="EOSError">The operating system could not supply the current time.</exception>
    constructor Create;
  end;

  /// <summary>Receives the failures from one publication after all subscribers have been called.</summary>
  /// <param name="aErrors">A copy of the subscriber failures in delivery order.</param>
  TPublishErrorHandler = procedure(const aErrors: TArray<TSubscriberError>) of object;

  /// <summary>Delivers events synchronously to subscribers of the explicitly selected event type.</summary>
  /// <remarks>
  ///   Base types receive no automatic notification. Subscribers borrow events and must not free them. Keep
  ///   subscriber objects alive until all outstanding calls finish.
  /// </remarks>
  TEventBus<TBase: TBaseEvent> = class
  strict private
    fLock: TLightweightMREW;
    fChannels: TObjectDictionary<PTypeInfo, TObject>;
    fOnPublishError: TPublishErrorHandler;

    function GetOrCreateChannel<T: TBase>: TMulticast<T>;

    function TryGetChannel<T: TBase>(out aChannel: TMulticast<T>): boolean;

    function Send<T: TBase>(const aEvent: T): TArray<TSubscriberError>;

    function GetOnPublishError: TPublishErrorHandler;

    procedure SetOnPublishError(const aValue: TPublishErrorHandler);

    procedure ReportErrors(const aErrors: TArray<TSubscriberError>);

    class procedure AppendErrors(
      var aErrors: TArray<TSubscriberError>;
      const aOther: TArray<TSubscriberError>); static;
  public
    /// <summary>Creates an event bus with no subscriptions or error handler.</summary>
    constructor Create;

    /// <summary>Releases the bus and its subscriptions without freeing subscriber objects.</summary>
    /// <remarks>Wait for all publications to finish before freeing the bus.</remarks>
    destructor Destroy; override;

    /// <summary>Gets or sets the handler called once after a publication if any subscribers failed.</summary>
    /// <remarks>The handler runs on the publishing thread. Keep its owner alive until delivery finishes. Handler exceptions propagate to the publisher.</remarks>
    property OnPublishError: TPublishErrorHandler read GetOnPublishError write SetOnPublishError;

    /// <summary>Registers a method to receive events published for type T.</summary>
    /// <param name="aHandler">The method to call. Nil and duplicate subscriptions are ignored.</param>
    procedure Subscribe<T: TBase>(const aHandler: TSubscriber<T>);

    /// <summary>Removes a handler from future deliveries for type T.</summary>
    /// <param name="aHandler">The registered method to remove. Nil and unknown methods are ignored.</param>
    /// <remarks>A delivery already in progress may still call the handler.</remarks>
    procedure Unsubscribe<T: TBase>(const aHandler: TSubscriber<T>);

    /// <summary>Takes ownership of the event, delivers it and returns any subscriber failures.</summary>
    /// <param name="aEvent">
    ///   The event to publish. The bus clears this reference before delivery and frees the event afterwards.
    ///   Nil is ignored.
    /// </param>
    function Publish<T: TBase>(var aEvent: T): TArray<TSubscriberError>; overload;

    /// <summary>
    ///   Takes ownership of both events, delivers the primary event first and returns failures in delivery
    ///   order.
    /// </summary>
    /// <param name="aEvent">The primary event, or nil to skip it.</param>
    /// <param name="aGroupEvent">The group event to deliver second, or nil to skip it.</param>
    /// <exception cref="EArgumentException">
    ///   Both arguments refer to the same non-nil object. Ownership remains with the caller.
    /// </exception>
    /// <remarks>The bus clears both references before delivery and frees both events afterwards.</remarks>
    function Publish<T: TBase; TGroup: TBase>(
      var aEvent: T;
      var aGroupEvent: TGroup): TArray<TSubscriberError>; overload;

    /// <summary>Delivers an event and returns any subscriber failures while the caller retains ownership.</summary>
    /// <param name="aEvent">
    ///   The event to publish, or nil to skip delivery. Keep it alive until the call returns.
    /// </param>
    function PublishBorrowed<T: TBase>(const aEvent: T): TArray<TSubscriberError>; overload;

    /// <summary>
    ///   Delivers the primary event followed by the group event and returns failures in delivery order.
    /// </summary>
    /// <param name="aEvent">The primary event, or nil to skip it.</param>
    /// <param name="aGroupEvent">The group event, or nil to skip it.</param>
    /// <remarks>The caller retains ownership of both events and must keep them alive until the call returns.</remarks>
    function PublishBorrowed<T: TBase; TGroup: TBase>(
      const aEvent: T;
      const aGroupEvent: TGroup): TArray<TSubscriberError>; overload;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows;
  {$ELSE}
  System.DateUtils,
  Posix.SysTime;
  {$ENDIF}

{ TSubscriberError }

{----------------------------------------------------------------------------------------------------------------------}
class function TSubscriberError.Create(
  const aException: TObject;
  const aValueType: string;
  const aSubscriberIndex: integer): TSubscriberError;
begin
  Result.ValueType := aValueType;
  Result.SubscriberIndex := aSubscriberIndex;
  Result.ExceptionClass := '';
  Result.MessageText := '';
  Result.StackTrace := '';

  if aException = nil then
  begin
    Result.MessageText := 'No exception object was available';
    exit;
  end;

  Result.ExceptionClass := aException.ClassName;

  if aException is Exception then
  begin
    var error := Exception(aException);

    Result.MessageText := error.Message;

    // Stack-trace providers are optional. A failing provider must not mask a subscriber exception.
    try
      Result.StackTrace := error.StackTrace;
    except
      Result.StackTrace := '';
    end;
  end
  else
    Result.MessageText := 'A non-Exception object was raised';
end;

{ EMulticastInvokeException }

{----------------------------------------------------------------------------------------------------------------------}
constructor EMulticastInvokeException.Create(const aErrors: TArray<TSubscriberError>);
begin
  fErrors := Copy(aErrors);

  if Length(fErrors) = 0 then
    inherited Create('Multicast invocation failed')
  else
    inherited CreateFmt('%d multicast subscriber(s) raised an exception. First: %s: %s',
      [Length(fErrors), fErrors[0].ExceptionClass, fErrors[0].MessageText]);
end;

{----------------------------------------------------------------------------------------------------------------------}
function EMulticastInvokeException.GetCount: integer;
begin
  Result := Length(fErrors);
end;

{----------------------------------------------------------------------------------------------------------------------}
function EMulticastInvokeException.GetErrors: TArray<TSubscriberError>;
begin
  Result := Copy(fErrors);
end;

{ TMulticast<T> }

{----------------------------------------------------------------------------------------------------------------------}
function TMulticast<T>.GetCount: integer;
begin
  fLock.BeginRead;
  try
    Result := Length(fSubscribers);
  finally
    fLock.EndRead;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMulticast<T>.Snapshot: TArray<TSubscriber<T>>;
begin
  fLock.BeginRead;
  try
    // Share the immutable array. Writers replace it rather than modifying it in place.
    Result := fSubscribers;
  finally
    fLock.EndRead;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMulticast<T>.Subscribe(const aSubscriber: TSubscriber<T>);
begin
  if not Assigned(aSubscriber) then exit;

  var target := TMethod(aSubscriber);

  fLock.BeginWrite;
  try
    for var subscriber in fSubscribers do
      if TMethod(subscriber) = target then exit;

    var count := Length(fSubscribers);
    var updated: TArray<TSubscriber<T>>;

    SetLength(updated, count + 1);

    for var i := 0 to Pred(count) do
      updated[i] := fSubscribers[i];

    updated[count] := aSubscriber;

    fSubscribers := updated;
  finally
    fLock.EndWrite;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMulticast<T>.Unsubscribe(const aSubscriber: TSubscriber<T>);
begin
  if not Assigned(aSubscriber) then exit;

  var target := TMethod(aSubscriber);

  fLock.BeginWrite;
  try
    var count := Length(fSubscribers);
    var index := -1;

    for var i := 0 to Pred(count) do
      if TMethod(fSubscribers[i]) = target then
      begin
        index := i;
        break;
      end;

    if index < 0 then exit;

    var updated: TArray<TSubscriber<T>>;

    SetLength(updated, count - 1);

    for var i := 0 to Pred(index) do
      updated[i] := fSubscribers[i];

    for var i := index + 1 to Pred(count) do
      updated[i - 1] := fSubscribers[i];

    fSubscribers := updated;
  finally
    fLock.EndWrite;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TMulticast<T>.Publish(const aValue: T): TArray<TSubscriberError>;
begin
  Result := nil;

  var subscribers := Snapshot;
  var errors: TList<TSubscriberError> := nil;
  var valueType: string := '';

  try
    for var i := 0 to High(subscribers) do
    begin
      var subscriber := subscribers[i];

      try
        subscriber(aValue);
      except
        if errors = nil then
        begin
          errors := TList<TSubscriberError>.Create;

          var info: PTypeInfo := TypeInfo(T);

          if info <> nil then
            valueType := GetTypeName(info);
        end;

        errors.Add(TSubscriberError.Create(ExceptObject, valueType, i));
      end;
    end;

    if errors <> nil then
      Result := errors.ToArray;
  finally
    errors.Free;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TMulticast<T>.PublishRaising(const aValue: T);
begin
  var errors := Publish(aValue);

  if Length(errors) > 0 then
    raise EMulticastInvokeException.Create(errors);
end;

{ TBaseEvent }

{----------------------------------------------------------------------------------------------------------------------}
constructor TBaseEvent.Create;
begin
  inherited Create;

  {$IFDEF MSWINDOWS}
  var utc: Winapi.Windows.TSystemTime;

  Winapi.Windows.GetSystemTime(utc);
  fOccurredAt := SystemTimeToDateTime(utc);
  {$ELSE}
  var utc: TTimeVal;

  // POSIX provides seconds and microseconds since the Unix epoch, independently of local time.
  if gettimeofday(utc, nil) <> 0 then
    RaiseLastOSError;

  fOccurredAt := IncMilliSecond(UnixToDateTime(utc.tv_sec, true), utc.tv_usec div 1000);
  {$ENDIF}
end;

{ TEventBus<TBase> }

{----------------------------------------------------------------------------------------------------------------------}
class procedure TEventBus<TBase>.AppendErrors(
  var aErrors: TArray<TSubscriberError>;
  const aOther: TArray<TSubscriberError>);
begin
  if Length(aOther) = 0 then exit;

  if Length(aErrors) = 0 then
  begin
    aErrors := aOther;
    exit;
  end;

  var count := Length(aErrors);

  SetLength(aErrors, count + Length(aOther));

  for var i := 0 to High(aOther) do
    aErrors[count + i] := aOther[i];
end;

{----------------------------------------------------------------------------------------------------------------------}
constructor TEventBus<TBase>.Create;
begin
  inherited Create;

  fChannels := TObjectDictionary<PTypeInfo, TObject>.Create([doOwnsValues]);
end;

{----------------------------------------------------------------------------------------------------------------------}
destructor TEventBus<TBase>.Destroy;
begin
  // Destruction requires quiescence: all operations must have completed.
  fChannels.Free;

  inherited Destroy;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.TryGetChannel<T>(out aChannel: TMulticast<T>): boolean;
var
  channel: TObject;
begin
  aChannel := nil;

  var info: PTypeInfo := TypeInfo(T);

  fLock.BeginRead;
  try
    Result := fChannels.TryGetValue(info, channel);

    if Result then
      aChannel := TMulticast<T>(channel);
  finally
    fLock.EndRead;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.GetOrCreateChannel<T>: TMulticast<T>;
var
  channel: TObject;
begin
  // Fast path: existing channels are retained for the lifetime of the bus.
  if TryGetChannel<T>(Result) then exit;

  var info: PTypeInfo := TypeInfo(T);

  fLock.BeginWrite;
  try
    // Another subscriber may have created the channel while we acquired the write lock.
    if not fChannels.TryGetValue(info, channel) then
    begin
      channel := TMulticast<T>.Create;

      try
        fChannels.Add(info, channel);
      except
        channel.Free;
        raise;
      end;
    end;

    Result := TMulticast<T>(channel);
  finally
    fLock.EndWrite;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TEventBus<TBase>.Subscribe<T>(const aHandler: TSubscriber<T>);
begin
  if not Assigned(aHandler) then exit;

  GetOrCreateChannel<T>.Subscribe(aHandler);
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TEventBus<TBase>.Unsubscribe<T>(const aHandler: TSubscriber<T>);
var
  channel: TMulticast<T>;
begin
  if not Assigned(aHandler) then exit;

  if TryGetChannel<T>(channel) then
    channel.Unsubscribe(aHandler);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.Send<T>(const aEvent: T): TArray<TSubscriberError>;
var
  channel: TMulticast<T>;
begin
  Result := nil;

  if aEvent = nil then exit;

  // Publishing does not create an empty channel.
  if TryGetChannel<T>(channel) then
    Result := channel.Publish(aEvent);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.GetOnPublishError: TPublishErrorHandler;
begin
  fLock.BeginRead;
  try
    Result := fOnPublishError;
  finally
    fLock.EndRead;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TEventBus<TBase>.SetOnPublishError(const aValue: TPublishErrorHandler);
begin
  fLock.BeginWrite;
  try
    fOnPublishError := aValue;
  finally
    fLock.EndWrite;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
procedure TEventBus<TBase>.ReportErrors(const aErrors: TArray<TSubscriberError>);
begin
  if Length(aErrors) = 0 then exit;

  var handler := GetOnPublishError;

  // Use an independent array so the callback cannot alter the result returned to the caller.
  // Like event subscribers, the handler is invoked without holding any bus lock.
  if Assigned(handler) then
    handler(Copy(aErrors));
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.PublishBorrowed<T>(const aEvent: T): TArray<TSubscriberError>;
begin
  Result := Send<T>(aEvent);

  ReportErrors(Result);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.PublishBorrowed<T, TGroup>(
  const aEvent: T;
  const aGroupEvent: TGroup): TArray<TSubscriberError>;
begin
  Result := Send<T>(aEvent);

  AppendErrors(Result, Send<TGroup>(aGroupEvent));

  ReportErrors(Result);
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.Publish<T>(var aEvent: T): TArray<TSubscriberError>;
begin
  var primary: T := aEvent;

  // Detach before Send so reentrant code cannot transfer this reference again.
  aEvent := default(T);

  try
    Result := PublishBorrowed<T>(primary);
  finally
    TObject(primary).Free;
  end;
end;

{----------------------------------------------------------------------------------------------------------------------}
function TEventBus<TBase>.Publish<T, TGroup>(
  var aEvent: T;
  var aGroupEvent: TGroup): TArray<TSubscriberError>;
begin
  if (aEvent <> nil) and (TObject(aEvent) = TObject(aGroupEvent)) then
    raise EArgumentException.Create('An event and its group event must be distinct instances');

  var primary: T := aEvent;
  var groupEvent: TGroup := aGroupEvent;

  aEvent := default(T);
  aGroupEvent := default(TGroup);

  try
    Result := Send<T>(primary);

    AppendErrors(Result, Send<TGroup>(groupEvent));

    ReportErrors(Result);
  finally
    try
      TObject(primary).Free;
    finally
      TObject(groupEvent).Free;
    end;
  end;
end;

end.
