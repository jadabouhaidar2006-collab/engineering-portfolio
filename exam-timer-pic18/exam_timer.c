#include <p18cxxx.h>
#include <BCDlib.h>
#include <delays.h>

#define START   PORTBbits.RB0
#define RESET   PORTBbits.RB1
#define EXTRA   PORTBbits.RB2
#define PAUSE   PORTAbits.RA0

#define GREEN   PORTAbits.RA1
#define YELLOW  PORTAbits.RA2
#define RED     PORTAbits.RA3

#define PRESSED  0
#define RELEASED 1

#define ONE_SECOND 50

unsigned int timeLeft;


void Setup(void);
void DisplayTime(unsigned int time);
void Idle(void);
void Running(void);
void Paused(void);
void Warning(void);
void Finished(void);
void Debounce(void);

unsigned char DelayOneSecond(void);
unsigned char DelayWarningSecond(void);

void main(void)
{
    Setup();

    while(1)
    {
        Idle();

        while(START == RELEASED)
        {
            DisplayTime(timeLeft);
        }

        Debounce();

        while(START == PRESSED);

        Debounce();

        Running();
    }
}

void Setup(void)
{
    ANSELA = 0x00;
    ANSELB = 0x00;
    ANSELC = 0x00;
    ANSELD = 0x00;

    INTCON2bits.RBPU = 0;

    WPUBbits.WPUB0 = 1;
    WPUBbits.WPUB1 = 1;
    WPUBbits.WPUB2 = 1;

    TRISAbits.RA0 = 1;
    TRISAbits.RA1 = 0;
    TRISAbits.RA2 = 0;
    TRISAbits.RA3 = 0;

    TRISBbits.RB0 = 1;
    TRISBbits.RB1 = 1;
    TRISBbits.RB2 = 1;

    TRISC = 0x00;
    TRISD = 0x00;           // changed: all PORTD pins now output

    PORTA = 0x00;
    PORTB = 0xFF;
    PORTC = 0x00;
    PORTD = 0x00;

    timeLeft = 5400;
}

void Idle(void)
{
    timeLeft = 5400;

    GREEN = 0;
    YELLOW = 0;
    RED = 0;

    DisplayTime(timeLeft);
}

void Running(void)
{
    unsigned char result;

    GREEN = 1;
    YELLOW = 0;
    RED = 0;

    while(timeLeft > 300)
    {
        DisplayTime(timeLeft);

        result = DelayOneSecond();

        if(result == 1)
            return;

        if(result == 2)
        {
            Paused();

            if(RESET == PRESSED)
                return;

            GREEN = 1;
            YELLOW = 0;
            RED = 0;
        }
        else
        {
            timeLeft--;
        }
    }
    Warning();
}

void Warning(void)
{
    unsigned char result;

    GREEN = 0;
    YELLOW = 0;
    RED = 0;

    while(timeLeft > 0)
    {
        DisplayTime(timeLeft);

        result = DelayWarningSecond();

        if(result == 1)
            return;

        if(result == 2)
        {
            Paused();

            if(RESET == PRESSED)
                return;

            GREEN = 0;
            YELLOW = 0;
            RED = 0;
        }
        else
        {
            timeLeft--;
        }
    }
    Finished();
}

void Paused(void)
{
    GREEN = 0;
    YELLOW = 1;
    RED = 0;

    DisplayTime(timeLeft);

    while(PAUSE == PRESSED)
    {
        if(RESET == PRESSED)
        {
            timeLeft = 5400;
            return;
        }
    }

    Debounce();
}

void Finished(void){
    GREEN = 0;
    YELLOW = 0;
    RED = 1;

    timeLeft = 0;
    DisplayTime(timeLeft);

    while(1)
    {
        if(RESET == PRESSED)
            return;

        if(EXTRA == PRESSED)
        {
            Debounce();

            timeLeft = 300;
            DisplayTime(timeLeft);

            RED = 0;

            while(EXTRA == PRESSED)
            {
                if(RESET == PRESSED)
                    return;
            }

            Debounce();

            Warning();
            return;
        }
    }
}



void DisplayTime(unsigned int time)
{
    unsigned char minutes;
    unsigned char seconds;
    unsigned char minTens;
    unsigned char minUnits;
    unsigned char secTens;
    unsigned char secUnits;

    minutes  = time / 60;
    seconds  = time % 60;

    minTens  = minutes / 10;
    minUnits = minutes % 10;
    secTens  = seconds / 10;
    secUnits = seconds % 10;

    // Left two BCDs: minutes ? full PORTD
    PORTD = (minTens << 4) | minUnits;

    // Right two BCDs: seconds ? full PORTC
    PORTC = (secTens << 4) | secUnits;
}

unsigned char DelayOneSecond(void)
{
    unsigned char i;

    for(i = 0; i < ONE_SECOND; i++)
    {
        Delay10KTCYx(1);

        if(RESET == PRESSED)
            return 1;

        if(PAUSE == PRESSED)
            return 2;
    }

    return 0;
}

unsigned char DelayWarningSecond(void)
{
    unsigned char i;

    for(i = 0; i < ONE_SECOND; i++)
    {
        if(i < ONE_SECOND / 2)
            RED = 1;
        else
            RED = 0;

        Delay10KTCYx(1);

        if(RESET == PRESSED)
            return 1;

        if(PAUSE == PRESSED)
            return 2;
    }

    RED = 0;
    return 0;
}

void Debounce(void)
{
    Delay10KTCYx(5);
}
