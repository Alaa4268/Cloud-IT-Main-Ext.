table 50001 "Lookup Data"
{
    Caption = 'Lookup Data';
    DataClassification = ToBeClassified;
    LookupPageId = "Data Lookup";
    fields
    {
        field(1; "Type"; Enum "General Type")
        {
            DataClassification = ToBeClassified;
            Caption = 'Type';

        }
        field(2; Code; Code[20])
        {
            DataClassification = ToBeClassified;
            Caption = 'Code';
        }

        field(3; Description; Text[100])
        {
            DataClassification = ToBeClassified;
        }

        field(4; "Is Delivery Payment"; Boolean)
        {
            DataClassification = ToBeClassified;

            trigger OnValidate()
            var
                DataRecs: Record "Lookup Data";
            begin
                if "Is Delivery Payment" then begin
                    clear(DataRecs);
                    DataRecs.SetFilter("Is Delivery Payment", '=%1', true);
                    DataRecs.SetFilter(Type, '=%1', Rec.Type);
                    DataRecs.SetFilter(Code, '<>%1', Rec.Code);
                    if DataRecs.FindFirst() then
                        Error('You cannot set this field as true for multiple payment types');
                end;
            end;
        }
    }

    keys
    {
        key(Key1; Type, Code)
        {
            Clustered = true;
        }
    }
}

