namespace Alumco.Alumco;
using Microsoft.Foundation.Attachment;
using Microsoft.Projects.Project.Setup;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Purchases.Document;
using Microsoft.Warehouse.Document;
using Microsoft.Projects.Project.Job;
using System.Automation;


codeunit 50002 "Workflow Evt Handling"
{

    #region Project
    procedure isProjectApprovalWorkflowEnabled(var Project: Record "Job"): Boolean
    begin
        exit(workflowMgt.CanExecuteWorkflow(Project, RunWorkflowOnSendProjectForApprovalCode()))
    end;


    procedure IsProjectPendingApproval(var Project: Record "Job"): Boolean
    begin
        exit(isProjectApprovalWorkflowEnabled(Project));
    end;



    procedure CheckApprovalPossible(var Project: Record "Job"): Boolean
    begin
        if (not IsProjectPendingApproval(Project)) then error(ProjectApprovalExistEr);
        if not ProjectTaskLinesExist(Project) then Error(ProjectLineExistEr);
        exit(true)
    end;

    local procedure ProjectTaskLinesExist(var Rec: Record Job): Boolean
    var
        ProjectTaskLines: Record "Job Task";
    begin
        clear(ProjectTaskLines);
        ProjectTaskLines.SetFilter("Job No.", Rec."No.");
        exit(ProjectTaskLines.FindFirst());
    end;

    local procedure UpdateDimInProject(var Rec: Record Job)
    var
    begin
        GLSetup.Get();
        IF 'PROJECT' = GLSetup."Global Dimension 1 Code" THEN
            Rec."Global Dimension 1 Code" := Rec."No.";
        IF 'PROJECT' = GLSetup."Global Dimension 2 Code" THEN
            Rec."Global Dimension 2 Code" := Rec."No.";
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approval Mgmt", 'OnSendRequestForApproval', '', false, false)]
    local procedure OnSendRequestForApproval(var Project: Record "Job")
    begin
        workflowMgt.HandleEvent(RunWorkflowOnSendProjectForApprovalCode, Project);

        UpdateDimInProject(Project);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approval Mgmt", 'OnCancelRequestForApproval', '', false, false)]
    local procedure OnCancelRequestForApproval(var Project: Record "Job")
    begin
        workflowMgt.HandleEvent(RunWorkflowOnCancelProjectForApprovalCode, Project);
    end;

    procedure RunWorkflowOnSendProjectForApprovalCode(): code[128]
    begin
        exit('RUNWORKFLOWONSENDPROJECTBEFORAPPROVAL')
    end;

    procedure RunWorkflowOnCancelProjectForApprovalCode(): code[128]
    begin
        exit('RUNWORKFLOWONCANCELPROJECTBEFORAPPROVAL')
    end;
    #endregion Project



    #region Payment Request
    procedure isPayReqApprovalWorkflowEnabled(var PayReq: Record "Payment Request Header"): Boolean
    begin
        exit(workflowMgt.CanExecuteWorkflow(PayReq, RunWorkflowOnSendPaymentRequestForApprovalCode()))
    end;

    procedure IsPayReqPendingApproval(var PayReq: Record "Payment Request Header"): Boolean
    begin

        exit(isPayReqApprovalWorkflowEnabled(PayReq));
        if (PayReq."Status" <> PayReq."Status"::Released) then exit(false);
    end;

    procedure CheckApprovalPossible(var PayReq: Record "Payment Request Header"): Boolean
    begin
        if not IsPayReqPendingApproval(PayReq) then error(PayReqApprovalExistEr);
        if not PaymentRequestLinesExist(PayReq) then Error(PayReqLineExistEr);
        exit(true);
    end;

    local procedure PaymentRequestLinesExist(var Rec: Record "Payment Request Header"): Boolean
    var
        PayReqLine: Record "Payment Request Line";
    begin
        clear(PayReqLine);
        PayReqLine.SetFilter("Document No.", Rec."No.");
        exit(PayReqLine.FindFirst());
    end;

    procedure RunWorkflowOnSendPaymentRequestForApprovalCode(): code[128]
    begin
        exit('RUNWORKFLOWONSENDAdvancedPaymentBEFORAPPROVAL')
    end;

    procedure RunWorkflowOnCancelPaymentRequestForApprovalCode(): code[128]
    begin
        exit('RUNWORKFLOWONCANCELAdvancedPaymentBEFORAPPROVAL')
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approval Mgmt", OnSendPayReqForApproval, '', false, false)]
    local procedure OnSendRequestPayReqForApproval(var PayReq: Record "Payment Request Header")
    begin
        workflowMgt.HandleEvent(RunWorkflowOnSendPaymentRequestForApprovalCode(), PayReq);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approval Mgmt", OnCancelPayReqForApproval, '', false, false)]
    local procedure OnCancelRequesPayReqForApproval(var PayReq: Record "Payment Request Header")
    begin
        workflowMgt.HandleEvent(RunWorkflowOnCancelPaymentRequestForApprovalCode(), PayReq);
    end;

    #endregion Payment Request




    #region General    
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Event Handling", 'OnAddWorkflowEventsToLibrary', '', true, true)]
    local procedure OnAddWorkflowEventsToLibrary()
    begin
        // Project ++
        workflowEventHandling.AddEventToLibrary(RunWorkflowOnSendProjectForApprovalCode(), DATABASE::"JOB", ProjectSendApproval, 0, false);
        workflowEventHandling.AddEventToLibrary(RunWorkflowOnCancelProjectForApprovalCode(), DATABASE::"JOB", ProjectCancelApproval, 0, false);
        // Project --


        //Payment Request ++
        workflowEventHandling.AddEventToLibrary(RunWorkflowOnSendPaymentRequestForApprovalCode(), DATABASE::"Payment Request Header", PayReqSendApproval, 0, false);
        workflowEventHandling.AddEventToLibrary(RunWorkflowOnCancelPaymentRequestForApprovalCode(), DATABASE::"Payment Request Header", PayReqCancelApproval, 0, false);
        //Payment Request --
    end;


    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Event Handling", 'OnAddWorkflowEventPredecessorsToLibrary', '', false, false)]
    local procedure OnAddWorkflowEventPredecessorsToLibrary(EventFunctionName: Code[128])
    begin
        case EventFunctionName of
            // Project 
            RunWorkflowOnCancelProjectForApprovalCode():
                workflowEventHandling.AddEventPredecessor(RunWorkflowOnCancelProjectForApprovalCode(), RunWorkflowOnSendProjectForApprovalCode);
            // Pay Req
            RunWorkflowOnCancelPaymentRequestForApprovalCode():
                workflowEventHandling.AddEventPredecessor(RunWorkflowOnCancelPaymentRequestForApprovalCode(), RunWorkflowOnSendPaymentRequestForApprovalCode());
            // General
            workflowEventHandling.RunWorkflowOnApproveApprovalRequestCode():
                workflowEventHandling.AddEventPredecessor(workflowEventHandling.RunWorkflowOnRejectApprovalRequestCode(), RunWorkflowOnSendProjectForApprovalCode())
        end;
    end;
    #endregion General





    var
        workflowMgt: Codeunit "Workflow Management";
        workflowEventHandling: Codeunit "Workflow Event Handling";
        ProjectSendApproval: Label ' Project Approval Requested';
        ProjectCancelApproval: Label ' Project Approval Cancelled';
        ProjectApprovalExistEr: Label 'No Project Workflow For This Document';
        ProjectLineExistEr: Label 'There is no existing line to be requested!';

        // Pay Req ++
        PayReqSendApproval: Label ' Payment Request Approval Requested';
        PayReqCancelApproval: Label ' Payment Request Approval Cancelled';
        PayReqApprovalExistEr: Label 'No Payment Request Workflow For This Document';
        PayReqLineExistEr: Label 'There is no existing line to be requested!';

        GLSetup: Record "General Ledger Setup";


}