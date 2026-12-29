default	rel

; external functions go here
extern	winfb_open
extern	winfb_pixels
extern	winfb_present
extern	winfb_poll
extern	winfb_close
extern	winfb_width
extern	winfb_height

; Extra files go here
%include "tools.asm"

; Program constant variables go here
%define EVENT_QUIT		1
%define	EVENT_KEY		2
%define EVENT_RESIZE		3
%define X11_KEY_SIM_ESCAPE_KEY	0xff1b

section	.rodata
title	db	"Chess game",0
debug1	db	"!",0
error1	db	"An error occured while trying to create the window",10,0
error2	db	"An error occured while fetching the pixel buffer",10,0

section .bss
handle		resq	1	; Contains the output of winfb_open
pixels		resq	1	; Pointer to the pixel buffer
eventCode	resq	1	; Stores the event code
frame		resd	1	; 4 byte animation frame counter
exitCode	resq	1	; Exit code of the program

section	.data:
windowWidth	dq	640
windowHeight	dq	480

section	.text
global	_start

; Function list:
;	_start
;	_exit
;	_fetchPixelBuffer
;	_updateWindowSize
;	_drawBoard

_start:
	and	rsp,-16					; Remove 16 from the stack pointer so as to include important data

	; Open a gui window
	mov	edi,[windowWidth]			; Pass the windows width to the function
	mov	esi,[windowHeight]			; Pass the windows height to the function
	lea	rdx,[title]				; Move the title pointer to the function
	call	winfb_open				; Call the winfb_open function
	test	rax,rax					; Check if the function failed
	jz	.windowOpenFail				; Execute the window opent fail function if the function did not execute properly
	mov	[handle],rax				; Move the output to handle

	; Get the pointer to the pixel buffer
	call	_fetchPixelBuffer			; Call the fetch pixel buffer function
.main:
	; get the poll data of the window
	mov	rdi,[handle]				; Move the window handle function to rdi
	lea	rsi,[eventCode]				; Pass the event code to the winfb poll function
	call	winfb_poll				; Call the winfb poll function

	; Handle events here
	cmp	eax,EVENT_QUIT				; Check if the user pressed on the x button
	je	.cleanup				; If the user pressed on the x button, clean up the program
	cmp	eax,EVENT_KEY				; Check if the user pressed a button
	jne	.main					; If the user didin't pressed a button, loop back
	cmp	qword [eventCode],X11_KEY_SIM_ESCAPE_KEY; Check if the user pressed escape
	je	.cleanup				; If the user pressed escape, close the window
	cmp	eax,EVENT_RESIZE			; Check if the user resized the window
	je	_updateWindowSize

	jmp	.main					; If the user did not pressed on x then go to the main loop

.windowOpenFail:
	push	52					; Push the number of bytes in the error message to the print function
	push	error1					; Push the pointer to the string to the print function
	call	_print					; Call the print function
	add	rsp,16					; Remove the two values from the stack
	mov	rax,1					; Move the new exit code to rax
	mov	[exitCode],rax				; Move the exit code to the exit code variable
	call	_exit					; Exit the program

.cleanup:
	mov	rdi,[handle]
	call	winfb_close
	xor	rax,rax
	mov	[exitCode],rax
	call	_exit

_exit:
	mov	edi,[exitCode]	; Move the exit code to the destination register
	mov	eax,60		; Set kernel function to terminate program
	syscall			; Call the kernel

; fetchPixelBuffer(handle)
; postconditions:
;	pixels pointer points to new pixel buffer
_fetchPixelBuffer:
	; Setup the stack frame
	push	rbp
	mov	rbp,rsp

	; Get the pointer to the pixel buffer
	mov	rdi,[handle]		; Fetch the window pointer from the parameters
	call	winfb_pixels		; Call the winfb_pixels function
	test	rax,rax			; Test the output of the test function
	jz	.pixelBufferFetchFail	; If fetching the pixel buffer failed, execute the pixel buffer fetch fail block
	mov	[pixels],rax		; Move the pointer to the pixels variable
	pop	rbp
	ret
.pixelBufferFetchFail:
	push	50			; Push the number of bytes of the error message into the print function
	push	error2			; Push the pointer to the error2 string to the print function
	call	_print			; Call the print function
	add	rsp,16			; Remove the parameters from the stack
	mov	rdi,[handle]		; Move the handle code into the destination register
	call	winfb_close		; Call the winfb_close function
	mov	qword [exitCode],2
	call	_exit			; Exit the program

; updateWindowSize()
; Updates the windows dimensions
; Pre-conditions:
;	NA
; Post-conditions:
;	rdi,rax are destroyed
_updateWindowSize:
	; Update the width
	mov	rdi,[handle]
	call	winfb_width
	mov	[windowWidth],rax

	; Update the height
	mov	rdi,[handle]
	call	winfb_height
	mov	[windowHeight],rax

	; Update the pixel buffer
	push	[handle]
	call	_fetchPixelBuffer
	add	rsp,8
	ret

; drawBoard()
; Draws the board of the game
; Pre-conditions:
;	NA
; Post-conditions:
;	The window now contains an image of the board
_drawBoard:

%define	startX		rsp+0x0				; Contains the first x pad
%define endX		rsp+0x8				; Contains the second x pad
%define startY		rsp+0x10			; Contains the first y pad
%define endY		rsp+0x18			; Contains the second y pad
%define	caseSize	rsp+0x20			; Contains the size of a case in pixels
%define	boardSize	rsp+0x28			; Contains the size of the board in pixels
%define smallPadding	rsp+0x30			; Contains a pointer pointing to the first smallest padding pair
%define largePadding	rsp+0x38			; Contains a pointer pointing to the first largest padding pair
%define smallSide	rsp+0x40			; Contains the value of the smallest side of the window in pixels
%define largeSide	rsp+0x48			; Contains the value of the largest side of the window in pixels

	; Set the stack frame
	push	rbp					; Save the previous stack base
	mov	rbp,rsp					; Start the stack frame

	; Reserve memory for the variables
	sub	rsp,0x30
	push	0
	push	0
	push	0
	push	0

	; Find the small/large side/padding
	cmp	qword [windowWidth],[windowHeight]	; width > height
	jg	.widthIsLargest				; if width > height, go to widthIsLargest block of code
	jle	.heightIsLargest			; else, go to heightIsLargest block of code
.widthIsLargest:
	mov	qword [largeSide],[windowWidth]		; Move the width of the window to the largeSide variable
	mov	qword [smallSize],[windowHeight]	; Move the height of the window to the smallSide
	mov	qword [largePadding],startX		; Move the startX pointer to the large padding pointer
	mov	qword [smallPadding],startY		; Move the startY pointer to the small padding pointer
	jmp	.findValues				; Jump to findValues block
.heightIsLargest:
	mov	qword [largeSide],[windowHeight]	; Move the height of the window to the largeSide variable
	mov	qword [largeSide],[windowWidth]		; Move the width of the window to the smallSide
	mov	qword [largePadding],startY		; Move the startY pointer to the large padding pointer
	mov	qword [smallPadding],startX		; Move the startX pointer to the small padding pointer

	; Find the missing values for case size, board size, startX/Y endX/Y
.findValues:

	; Find the cases size
	mov	rax,[smallSide]				; Move the small side value to the numerator
	mov	rbx,8					; Add 8 to the denumerator
	div	rbx					; smallSide/8
	mov	[caseSize],rax

	; Find the small padding size by setting it as the space that will not be used by the board (ie the modulus of smallSide/8)
	mov	rbx,[smallPadding]			; Move the smallPadding pointer to rbx
	add	rbx,8					; Switch to the second pad
	mov	[rbx],rdx				; Move the modulus to the pad

	; Find the size of the board as a whole
	mov	rax,[smallSide]				; Move the small side to rax
	sub	rax,[rbx]				; Remove the pad length
	mov	[boardSize],rax				; Store the result to boardSize

	; Find the size of the larger paddings
	mov	rax,[largeSide]				; Move the value of the large side to rax
	sub	rax,[boardSize]				; Remove the boards length from the large side
	mov	rbx,2					; Move 2 to the denominator
	div	rbx					; The length of the two pads divided by two
	mov	rcx,[largePadding]			; Move the pointer to the large padding to rcx
	mov	[rcx],rax				; Move the size of the first padding to the first pad
	mov	rbx,rcx					; Copy the pointer of the first pad to rbx
	add	rbx,8					; Move the pointer to the second pad
	mov	qword [rbx],[rcx]			; Move the length of the first pad to the second
	add	[rbx],rdx				; Add the modulus to the second pad
