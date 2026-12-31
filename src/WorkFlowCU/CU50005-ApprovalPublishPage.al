codeunit 50005 "Approval Publish Page"
{
    procedure ConditionalPageID(RecordRef: RecordRef): Integer
    var
        Project: Record "Job";
        AdvPay: Record "Payment Request Header";
    begin
        case RecordRef.Number of
            DATABASE::"Job":
                BEGIN
                    RecordRef.SetTable(Project);
                    exit(Page::"Job Card");
                END;
            Database::"Payment Request Header":
                begin
                    RecordRef.SetTable(AdvPay);
                    exit(Page::"Payment Request Card");
                end;
        end;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Page Management", 'OnAfterGetPageID', '', false, false)]
    local procedure OnAfterGetPageID(var PageID: Integer; var RecordRef: RecordRef)
    begin
        if PageID = 0 then
            PageID := ConditionalPageID(RecordRef)
    end;
}